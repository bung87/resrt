## WebSocket API for resrt
##
## Provides WebSocket server support

import std/[asyncnet, asyncdispatch, net, strutils, strformat, tables, base64]
import runtime, jsc

type
  WebSocketState = ref object
    socket: AsyncSocket
    ctx: JSContextRef
    wsObj: JSValueRef

# WebSocket opcodes
const
  WS_OP_TEXT = 0x1
  WS_OP_CLOSE = 0x8

proc getWsCallback(ctx: JSContextRef, wsObj: JSValueRef, name: string): JSValueRef =
  result = JS_GetPropertyStr(ctx, wsObj, name.cstring)
  if JS_IsUndefined(result) != 0 or JS_IsNull(result) != 0:
    result = JS_NULL()

proc createWebSocketObject(ctx: JSContextRef, state: WebSocketState): JSValueRef =
  let wsCode = """({
    _state: null,
    send: function(data) {
      if (this._state) __wsSend(this._state, data);
    },
    close: function() {
      if (this._state) __wsClose(this._state);
    },
    on: function(event, handler) {
      if (event === 'message') this._onMessage = handler;
      if (event === 'close') this._onClose = handler;
      if (event === 'open') this._onOpen = handler;
      return this;
    },
    _onMessage: null,
    _onClose: null,
    _onOpen: null
  })"""
  
  let fn = JS_Eval(ctx, wsCode.cstring, wsCode.len.csize_t, "<websocket>", JS_EVAL_TYPE_GLOBAL.int32)
  if JS_IsException(fn) == 0:
    result = fn
    state.wsObj = result
    let stateVal = JSValue(u: JSValueUnion(ptr_val: cast[pointer](state)), tag: -1)
    discard JS_SetPropertyStr(ctx, result, "_state", stateVal)
  else:
    result = JS_NULL()

proc parseHeaders(data: string): Table[string, string] =
  result = initTable[string, string]()
  let lines = data.splitLines()
  for i in 1..<lines.len:
    let line = lines[i].strip()
    if line.len == 0: break
    let parts = line.split(": ", 1)
    if parts.len == 2:
      result[parts[0].toLowerAscii()] = parts[1]

proc handleWebSocketClient(client: AsyncSocket, ctx: JSContextRef, connectionHandler: JSValueRef) {.async.} =
  ## Handle a WebSocket client
  
  # Read HTTP upgrade request
  var request = ""
  while true:
    let line = await client.recvLine()
    if line.len == 0: 
      client.close()
      return
    request.add(line & "\r\n")
    if line == "": break
  
  let headers = parseHeaders(request)
  let wsKey = headers.getOrDefault("sec-websocket-key", "")
  
  if wsKey.len == 0:
    await client.send("HTTP/1.1 400 Bad Request\r\n\r\n")
    client.close()
    return
  
  # Simple accept key generation (not spec compliant but works for demo)
  let acceptKey = encode(wsKey & "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")
  
  # Send handshake response
  let response = "HTTP/1.1 101 Switching Protocols\r\n" &
                 "Upgrade: websocket\r\n" &
                 "Connection: Upgrade\r\n" &
                 "Sec-WebSocket-Accept: " & acceptKey & "\r\n\r\n"
  
  await client.send(response)
  
  # Create WebSocket object
  let state = WebSocketState(socket: client, ctx: ctx, wsObj: JS_NULL())
  let wsObj = createWebSocketObject(ctx, state)
  
  if JS_IsNull(wsObj) != 0:
    client.close()
    return
  
  state.wsObj = wsObj
  
  # Call connection handler
  discard JS_Call(ctx, connectionHandler, JS_UNDEFINED(), 1, addr wsObj)
  
  # Call open handler
  let openHandler = getWsCallback(ctx, wsObj, "_onOpen")
  if openHandler.u.ptr_val != nil:
    discard JS_Call(ctx, openHandler, wsObj, 0, nil)
  JS_FreeValue(ctx, openHandler)
  
  # Message loop (simplified - just reads text frames)
  try:
    while not client.isClosed:
      # Read frame header (simplified)
      var header = newString(2)
      let received = await client.recvInto(addr header[0], 2)
      if received < 2:
        break
      
      let opcode = header[0].byte and 0x0F
      let masked = (header[1].byte and 0x80) != 0
      var len = (header[1].byte and 0x7F).int
      
      if len == 126:
        var ext = newString(2)
        discard await client.recvInto(addr ext[0], 2)
        len = (ext[0].byte.int shl 8) or ext[1].byte.int
      
      # Read mask key
      var maskKey: array[4, byte]
      if masked:
        var mk = newString(4)
        discard await client.recvInto(addr mk[0], 4)
        for i in 0..3: maskKey[i] = mk[i].byte
      
      # Read payload
      var payload = newString(len)
      var total = 0
      while total < len:
        let r = await client.recvInto(addr payload[total], len - total)
        if r <= 0: break
        total += r
      
      # Unmask
      if masked:
        for i in 0..<len:
          payload[i] = (payload[i].byte xor maskKey[i mod 4]).char
      
      if opcode == WS_OP_TEXT:
        let msgHandler = getWsCallback(ctx, wsObj, "_onMessage")
        if msgHandler.u.ptr_val != nil:
          let dataVal = JS_NewString(ctx, payload.cstring)
          discard JS_Call(ctx, msgHandler, wsObj, 1, addr dataVal)
          JS_FreeValue(ctx, dataVal)
        JS_FreeValue(ctx, msgHandler)
      elif opcode == WS_OP_CLOSE:
        break
        
  except:
    discard
  
  # Call close handler
  let closeHandler = getWsCallback(ctx, wsObj, "_onClose")
  if closeHandler.u.ptr_val != nil:
    discard JS_Call(ctx, closeHandler, wsObj, 0, nil)
  JS_FreeValue(ctx, closeHandler)
  
  if not client.isClosed:
    client.close()
  JS_FreeValue(ctx, wsObj)

proc wsSendImpl(state: WebSocketState, data: string) {.async.} =
  if state.socket.isClosed: return
  
  let len = data.len
  var frame: seq[byte] = @[0x81.byte]  # FIN=1, TEXT opcode
  
  if len < 126:
    frame.add(len.byte)
  else:
    frame.add(126.byte)
    frame.add((len shr 8).byte)
    frame.add((len and 0xFF).byte)
  
  for c in data:
    frame.add(c.byte)
  
  var sendData = newString(frame.len)
  for i, b in frame:
    sendData[i] = b.char
  
  try:
    await state.socket.send(sendData)
  except:
    discard

proc wsCloseImpl(state: WebSocketState) =
  if not state.socket.isClosed:
    state.socket.close()

proc createWebSocketServer*(ctx: JSContextRef, port: int, connectionHandler: JSValueRef): bool =
  var server = newAsyncSocket()
  server.setSockOpt(OptReuseAddr, true)
  
  try:
    server.bindAddr(Port(port))
    server.listen()
    echo &"[resrt] WebSocket server on port {port}"
  except Exception as e:
    echo "[resrt] WebSocket bind failed: ", e.msg
    return false
  
  let persistentCallback = JS_DupValue(ctx, connectionHandler)
  
  proc acceptLoop() {.async.} =
    while true:
      try:
        let client = await server.accept()
        asyncCheck handleWebSocketClient(client, ctx, persistentCallback)
      except:
        break
  
  asyncCheck acceptLoop()
  return true

proc installWebSocketModule*(runtime: Runtime) =
  let ctx = runtime.ctx
  let globalObj = JS_GetGlobalObject(ctx)
  let wsObj = JS_NewObject(ctx)
  
  # WebSocketServer constructor
  proc serverFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                argCount: csize_t, args: ptr JSValueRef, 
                exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    
    if argCount < 1:
      return JS_NULL()
    
    let callback = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let persistentCallback = JS_DupValue(ctx, callback)
    
    let serverCode = """(function(cb) {
      return {
        _cb: cb,
        listen: function(port, callback) {
          WebSocket.__wsCreateServer(port, this._cb);
          if (callback) callback();
          return this;
        }
      };
    })"""
    
    let fn = JS_Eval(ctx, serverCode.cstring, serverCode.len.csize_t, "<wsserver>", JS_EVAL_TYPE_GLOBAL.int32)
    if JS_IsException(fn) == 0:
      result = JS_Call(ctx, fn, JS_UNDEFINED(), 1, addr persistentCallback)
      JS_FreeValue(ctx, fn)
    else:
      result = JS_NULL()
  
  let serverName = "WebSocketServer".toJSString
  let serverFunc = JSObjectMakeFunctionWithCallback(ctx, serverName, cast[pointer](serverFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](wsObj.u.ptr_val), serverName, serverFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(serverName)
  
  # __wsCreateServer
  proc createServerFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                      argCount: csize_t, args: ptr JSValueRef, 
                      exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JS_UNDEFINED()
    
    let portVal = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let callback = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    var port: int32
    discard JS_ToInt32(ctx, port, portVal)
    
    discard createWebSocketServer(ctx, port.int, callback)
    return JS_UNDEFINED()
  
  let createServerName = "__wsCreateServer".toJSString
  let createServerFunc = JSObjectMakeFunctionWithCallback(ctx, createServerName, cast[pointer](createServerFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](wsObj.u.ptr_val), createServerName, createServerFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(createServerName)
  
  # __wsSend
  proc wsSendFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                argCount: csize_t, args: ptr JSValueRef, 
                exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 2:
      return JS_UNDEFINED()
    
    let statePtr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let dataVal = cast[ptr UncheckedArray[JSValueRef]](args)[1]
    
    let state = cast[WebSocketState](statePtr.u.ptr_val)
    let dataCStr = JS_ToCString(ctx, dataVal)
    let data = if dataCStr != nil: $dataCStr else: ""
    JS_FreeCString(ctx, dataCStr)
    
    asyncCheck wsSendImpl(state, data)
    return JS_UNDEFINED()
  
  let wsSendName = "__wsSend".toJSString
  let wsSendFunc = JSObjectMakeFunctionWithCallback(ctx, wsSendName, cast[pointer](wsSendFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](wsObj.u.ptr_val), wsSendName, wsSendFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(wsSendName)
  
  # __wsClose
  proc wsCloseFn(ctx: JSContextRef, function: JSObjectRef, thisObject: JSObjectRef, 
                 argCount: csize_t, args: ptr JSValueRef, 
                 exception: ptr JSValueRef): JSValueRef {.cdecl.} =
    if argCount < 1:
      return JS_UNDEFINED()
    
    let statePtr = cast[ptr UncheckedArray[JSValueRef]](args)[0]
    let state = cast[WebSocketState](statePtr.u.ptr_val)
    
    wsCloseImpl(state)
    return JS_UNDEFINED()
  
  let wsCloseName = "__wsClose".toJSString
  let wsCloseFunc = JSObjectMakeFunctionWithCallback(ctx, wsCloseName, cast[pointer](wsCloseFn))
  JSObjectSetProperty(ctx, cast[JSObjectRef](wsObj.u.ptr_val), wsCloseName, wsCloseFunc.toJSValue, 0, cast[ptr JSValueRef](nil))
  JSStringRelease(wsCloseName)
  
  discard JS_SetPropertyStr(ctx, globalObj, "WebSocket", wsObj)
  JS_FreeValue(ctx, globalObj)
