## Basic tests for resrt runtime

import std/[unittest, os]
import resrt/[runtime, primitives]

suite "Runtime":
  
  test "create and destroy runtime":
    var rt = newRuntime()
    rt.destroy()
  
  test "execute simple JavaScript":
    var rt = newRuntime()
    defer: rt.destroy()
    
    rt.setupConsole()
    
    let result = rt.execute("40 + 2", "<test>")
    check rt.toInt(result) == 42
  
  test "execute string concatenation":
    var rt = newRuntime()
    defer: rt.destroy()
    
    let result = rt.execute("'Hello, ' + 'World!'", "<test>")
    check rt.toStr(result) == "Hello, World!"
  
  test "console.log works":
    var rt = newRuntime()
    defer: rt.destroy()
    
    rt.setupConsole()
    
    # Should not throw
    discard rt.execute("console.log('Test message')", "<test>")
  
  test "set and get global":
    var rt = newRuntime()
    defer: rt.destroy()
    
    let value = rt.toJSValue(42)
    rt.setGlobal("testVar", value)
    
    let retrieved = rt.getGlobal("testVar")
    check rt.toInt(retrieved) == 42
