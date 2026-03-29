## ReScript Primitive Implementations for QuickJS

import runtime, jsc

# Global exception ID counter
var gExnIdCounter = 0

# Console implementation
proc setupConsole*(runtime: Runtime) =
  ## Setup console.log, console.error, etc.
  
  # Note: This is a stub - proper C function binding is complex
  # For now, we just create an empty console object
  let console = JS_NewObject(runtime.ctx)
  runtime.setGlobal("console", console)

# Caml_obj primitives
proc installCamlObj*(runtime: Runtime) =
  ## Install Caml_obj (object operations)
  let camlObj = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Caml_obj", camlObj)

# Caml_array primitives
proc installCamlArray*(runtime: Runtime) =
  ## Install Caml_array (array operations)
  let camlArray = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Caml_array", camlArray)

# Belt_Array primitives
proc installBeltArray*(runtime: Runtime) =
  ## Install Belt_Array (Belt standard library)
  let beltArray = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Belt_Array", beltArray)

# Belt_Int primitives
proc installBeltInt*(runtime: Runtime) =
  ## Install Belt_Int
  let beltInt = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Belt_Int", beltInt)

# Caml_int32 primitives
proc installCamlInt32*(runtime: Runtime) =
  ## Install Caml_int32
  let camlInt32 = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Caml_int32", camlInt32)

# Caml_int64 primitives
proc installCamlInt64*(runtime: Runtime) =
  ## Install Caml_int64
  let camlInt64 = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Caml_int64", camlInt64)

# Caml_exceptions primitives
proc installCamlExceptions*(runtime: Runtime) =
  ## Install Caml_exceptions
  let camlExn = JS_NewObject(runtime.ctx)
  runtime.setGlobal("Caml_exceptions", camlExn)

# Install all primitives
proc installPrimitives*(runtime: Runtime) =
  ## Install all primitive functions
  runtime.setupConsole()
  runtime.installCamlObj()
  runtime.installCamlArray()
  runtime.installBeltArray()
  runtime.installBeltInt()
  runtime.installCamlInt32()
  runtime.installCamlInt64()
  runtime.installCamlExceptions()
