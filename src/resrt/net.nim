## TCP Socket API for resrt
##
## Provides Node.js-style net module for TCP sockets

import std/[asyncnet, asyncdispatch, strutils, strformat]
import runtime, jsc

type
  SocketState = ref object
    reader: AsyncSocket
    writer: AsyncSocket
    ctx: JSContextRef
    socketObj: JSValueRef
  
  PendingData = object
    state: pointer
    data: string
    isClose: bool
    isError: bool
    errorMsg: string

var gPendingData: seq[PendingData] = @[]
var gServerSockets: seq[AsyncSocket] = @[]

proc getSocketCallback(ctx: JSContextRef, socketObj: JSValueRef, name: string): JSValueRef =
  result = JS_GetPropertyStr(ctx, socketObj, name.cstring)
  if JS_IsUndefined(result) != 0 or JS_IsNull(result) != 0:
    result = JS_NULL()

proc processPendingSockets(runtime: Runtime) =
  ## Process any pending socket data (called from event loop)
  let ctx = runtime.ctx
  
  for item in gPendingData:
    let state = cast[SocketState](item.state)
    if state.socketObj.u.ptr_val == nil:
      continue
    
    if item.isClose:
      let closeHandler = getSocketCallback(ctx, state.socketObj, "_onClose")
      if closeHandler.u.ptr_val != nil:
        discard JS_Call(ctx, closeHandler, state.socketObj, 0, nil)
      JS_FreeValue(ctx, closeHandler)
    elif item.isError:
      let errorHandler = getSocketCallback(ctx, state.socketObj, "_onError")
      if errorHandler.u.ptr_val != nil:
        let errVal = JS_NewString(ctx, item.errorMsg.cstring)
        discard JS_Call(ctx, errorHandler, state.socketObj, 1, addr errVal)
        JS_FreeValue(ctx, errVal)
      JS_FreeValue(ctx, errorHandler)
    else:
      let dataHandler = getSocketCallback(ctx, state.socketObj, "_onData")
      if dataHandler.u.ptr_val != nil:
        let dataVal = JS_NewString(ctx, item.data.cstring)
        discard JS_Call(ctx, dataHandler, state.socketObj, 1, addr dataVal)
        JS_FreeValue(ctx, dataVal)
      JS_FreeValue(ctx, dataHandler)
  
  gPendingData.setLen(0)

proc createSocketObject(ctx: JSContextRef): tuple[obj: JSValueRef, state: SocketState] =
  let socketCode = """
  ({
    _state: null,
    write: function(data) {
      if (this._state) net.__socketWrite(this._state, data);
    },
    end: function() {
      if (this._state) net.__socketEnd(this._state);
    },
    on: function(event, handler) {
      if (event === 'data') this._onData = handler;
      if (event === 'close') this._onClose = handler;
      if (event === 'error') this._onError = handler;
      return this;
    },
    _onData: null,
    _onClose: null,
    _onError: null
  })
  """
  
  let fn = JS_Eval(ctx, socketCode.cstring, socketCode.len.csize_t, "<socket>", JS_EVAL_TYPE_GLOBAL.int32)
  if JS_IsException(fn) == 0:
    result.obj = fn
    let state = SocketState(reader: nil, writer: nil, ctx: ctx, socketObj: fn)
    result.state = state
    # Store state pointer
    let stateVal = JSValue(u: JSValueUnion(ptr_val: cast[pointer](state)), tag: -1)
    discard JS_SetPropertyStr(ctx, fn, "_state", stateVal)
  else:
    result.obj = JS_NULL()
    result.state = nil

proc handleClientAsync(clientSocket: AsyncSocket, ctx: JSContextRef, connectionHandler: JSValueRef) {.async.} =
  let (socketObj, state) = createSocketObject(ctx)
  if JS_IsNull(socketObj) != 0:
    clientSocket.close()
    return
  
  state.reader = clientSocket
  state.writer = clientSocket
  state.socketObj = socketObj
  
  # Call connection handler
  discard JS_Call(ctx, connectionHandler, JS_UNDEFINED(), 1, addr socketObj)
  
  # Read loop
  try:
    while not clientSocket.isClosed:
      let line = await clientSocket.recvLine()
      if line.len == 0:
        gPendingData.add(PendingData(state: cast[pointer](state), data: "", isClose: true, isError: false))
        break
      
      gPendingData.add(PendingData(state: cast[pointer](state), data: line, isClose: false, isError: false))
      
  except Exception as e:
    gPendingData.add(PendingData(state: cast[pointer](state), data: "", isClose: false, isError: true, errorMsg: e.msg))
  
  if not clientSocket.isClosed:
    clientSocket.close()

proc createServer*(ctx: JSContextRef, connectionHandler: JSValueRef, port: int): bool =
  var serverSocket = newAsyncSocket()
  serverSocket.setSockOpt(OptReuseAddr, true)
  try:
    serverSocket.bindAddr(Port(port))
    serverSocket.listen()
    echo &"[resrt] TCP server on port {port}"
  except Exception as e:
    echo "[resrt] Failed to bind: ", e.msg
    return false
  
  gServerSockets.add(serverSocket)
  let persistentCallback = JS_DupValue(ctx, connectionHandler)
  
  proc acceptLoop() {.async.} =
    while true:
      try:
        let client = await serverSocket.accept()
        asyncCheck handleClientAsync(client, ctx, persistentCallback)
      except Exception as e:
        echo "[resrt] Accept error: ", e.msg
        break
  
  asyncCheck acceptLoop()
  return true

proc socketWriteImpl(state: SocketState, data: string) {.async.} =
  if state.writer != nil and not state.writer.isClosed:
    try:
      await state.writer.send(data & "\n")
    except:
      discard

proc socketEndImpl(state: SocketState) =
  if state.writer != nil and not state.writer.isClosed:
    state.writer.close()

proc installNetModule*(runtime: Runtime) =
  let ctx = runtime.ctx
  let globalObj = JS_GetGlobalObject(ctx)
  let netObj = JS_NewObject(ctx)
  
  # net.createServer
  proc createServerFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                      argCount: csize_t, args: ptr JSValueRef, 
                      exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JS_NULL()
    
    let callback = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let persistentCallback = JS_DupValue(ctx, callback)
    
    let serverCode = """
    (function(cb) {
      return {
        _cb: cb,
        listen: function(port, callback) {
          net.__createServer(this._cb, port);
          if (callback) callback();
          return this;
        }
      };
    })
    """
    
    let fn = JS_Eval(ctx, serverCode.cstring, serverCode.len.csize_t, "<server>", JS_EVAL_TYPE_GLOBAL.int32)
    if JS_IsException(fn) == 0:
      result = JS_Call(ctx, fn, JS_UNDEFINED(), 1, addr persistentCallback)
      JS_FreeValue(ctx, fn)
    else:
      result = JS_NULL()
  
  let createServerName = "createServer".toJSString
  let createServerFunc = JSObjectMakeFunctionWithCallback(ctx, createServerName, cast[pointer](createServerFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](netObj.u.ptr_val), createServerName, createServerFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(createServerName)
  
  # __createServer
  proc createServerInternal(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                            argCount: csize_t, args: ptr JSValueRef, 
                            exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JS_UNDEFINED()
    
    let callback = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let portVal = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    var port: int32
    discard JS_ToInt32(ctx, port, portVal)
    
    discard createServer(ctx, callback, port.int)
    return JS_UNDEFINED()
  
  let createServerInternalName = "__createServer".toJSString
  let createServerInternalFunc = JSObjectMakeFunctionWithCallback(ctx, createServerInternalName, cast[pointer](createServerInternal))
  JSObjectSetProperty(ctx, cast[JSObjectRef](netObj.u.ptr_val), createServerInternalName, createServerInternalFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(createServerInternalName)
  
  # __socketWrite
  proc socketWriteFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                     argCount: csize_t, args: ptr JSValueRef, 
                     exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JS_UNDEFINED()
    
    let statePtr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let dataVal = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    let state = cast[SocketState](statePtr.u.ptr_val)
    let dataCStr = JS_ToCString(ctx, dataVal)
    let data = if dataCStr != nil: $dataCStr else: ""
    JS_FreeCString(ctx, dataCStr)
    
    asyncCheck socketWriteImpl(state, data)
    return JS_UNDEFINED()
  
  let socketWriteName = "__socketWrite".toJSString
  let socketWriteFunc = JSObjectMakeFunctionWithCallback(ctx, socketWriteName, cast[pointer](socketWriteFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](netObj.u.ptr_val), socketWriteName, socketWriteFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(socketWriteName)
  
  # __socketEnd
  proc socketEndFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                   argCount: csize_t, args: ptr JSValueRef, 
                   exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JS_UNDEFINED()
    
    let statePtr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let state = cast[SocketState](statePtr.u.ptr_val)
    
    socketEndImpl(state)
    return JS_UNDEFINED()
  
  let socketEndName = "__socketEnd".toJSString
  let socketEndFunc = JSObjectMakeFunctionWithCallback(ctx, socketEndName, cast[pointer](socketEndFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](netObj.u.ptr_val), socketEndName, socketEndFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(socketEndName)
  
  discard JS_SetPropertyStr(ctx, globalObj, "net", netObj)
  JS_FreeValue(ctx, globalObj)

proc runNetEventLoop*(runtime: Runtime) =
  ## Process socket events
  if gServerSockets.len == 0:
    return
  
  while gServerSockets.len > 0:
    try:
      asyncdispatch.poll(50)
      processPendingSockets(runtime)
      discard runtime.executePendingJobs()
    except Exception as e:
      echo "[resrt] Net loop error: ", e.msg
      break
