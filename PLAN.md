# ReScript Runtime via JavaScriptCore - Implementation Plan

## Overview

This project aims to create a ReScript runtime that executes compiled ReScript code using JavaScriptCore (JSC) instead of V8 or Node.js. This enables:

- **Native iOS/macOS integration**: Direct embedding in Swift/Objective-C apps
- **Lightweight runtime**: Smaller footprint compared to V8-based solutions
- **Apple ecosystem synergy**: Leverage system-integrated JSC framework
- **Alternative backend**: Decouple from Node.js for specific use cases

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    ReScript Source Code (.res)                   │
└─────────────────────────────────────────────────────────────────┘
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────┐
│              ReScript Compiler (rescript)                        │
│         Compiles to JavaScript (ES6/CommonJS)                    │
└─────────────────────────────────────────────────────────────────┘
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────┐
│              ReScript Runtime for JSC (this project)             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────┐  │
│  │   Runtime    │  │  JSC Bindings │  │   Module Loader      │  │
│  │  Primitives  │  │    (C API)    │  │  (ES6/CJS support)   │  │
│  │  (Caml_*)    │  │               │  │                      │  │
│  └──────────────┘  └──────────────┘  └──────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────┐
│              JavaScriptCore (JSC) Engine                         │
│         Parser → Bytecode → Interpreter → JIT                    │
└─────────────────────────────────────────────────────────────────┘
```

## Project Structure

```
resrt/
├── include/                     # Public headers
│   └── resrt/
│       ├── runtime.h           # Main runtime API
│       ├── jsc_bindings.h      # JSC C++ wrapper
│       └── module_loader.h     # Module resolution
├── src/
│   ├── runtime/                # Core runtime implementation
│   │   ├── runtime.cpp
│   │   ├── context.cpp         # JSC context management
│   │   └── value.cpp           # Value conversion utilities
│   ├── primitives/             # ReScript primitive implementations
│   │   ├── caml_obj.cpp        # Object operations
│   │   ├── caml_array.cpp      # Array operations
│   │   ├── caml_string.cpp     # String operations
│   │   ├── caml_curry.cpp      # Currying support
│   │   ├── caml_exceptions.cpp # Exception handling
│   │   ├── caml_int64.cpp      # 64-bit integer support
│   │   ├── caml_float.cpp      # Float operations
│   │   └── caml_io.cpp         # Console/IO operations
│   ├── modules/                # Module system
│   │   ├── loader.cpp          # Module loader implementation
│   │   ├── resolver.cpp        # Path resolution
│   │   └── cache.cpp           # Module caching
│   └── bindings/               # JSC C API bindings
│       ├── jsc_context.cpp
│       ├── jsc_value.cpp
│       ├── jsc_object.cpp
│       └── jsc_function.cpp
├── runtime-js/                 # JavaScript runtime helpers
│   ├── resrt-rt.js             # Runtime bootstrap
│   └── polyfills/              # JSC-specific polyfills
├── tests/
│   ├── unit/                   # Unit tests
│   └── integration/            # Integration tests with .res files
├── examples/
│   ├── hello-world/
│   ├── cli-app/
│   └── ios-integration/
├── cmake/                      # CMake modules
├── docs/                       # Documentation
└── scripts/                    # Build and test scripts
```

## Core Components

### 1. JSC Context Management

```cpp
// include/resrt/runtime.h
namespace resrt {

class Runtime {
public:
    static std::unique_ptr<Runtime> create(const Config& config);
    
    // Execute compiled ReScript JS
    Value execute(const std::string& js_code, const std::string& source_url = "<main>");
    
    // Load and execute a module
    Value loadModule(const std::filesystem::path& path);
    
    // Access global object
    Object global() const;
    
    // Register native modules
    void registerNativeModule(const std::string& name, NativeModuleFactory factory);
    
private:
    JSGlobalContextRef ctx_;
    std::unique_ptr<ModuleLoader> module_loader_;
    std::unique_ptr<PrimitiveRegistry> primitives_;
};

} // namespace resrt
```

### 2. Runtime Primitives Mapping

ReScript compiler generates calls to `Caml_*` functions. We implement these in C++ using JSC API:

| ReScript Primitive | JSC Implementation |
|-------------------|-------------------|
| `Caml_obj.caml_obj_dup` | `JSObjectCopy` / custom deep copy |
| `Caml_obj.caml_obj_equal` | `JSValueIsEqual` |
| `Caml_obj.caml_obj_tag` | `JSObjectGetProperty` on tag |
| `Caml_array.caml_array_concat` | `JSObjectMakeArray` + concat |
| `Caml_array.caml_array_sub` | `JSObjectGetPropertyAtIndex` loop |
| `Caml_curry.js` | Native function currying |
| `Caml_exceptions.caml_raise` | `JSObjectMakeError` + throw |
| `Caml_string.caml_string_concat` | `JSStringCreateWithUTF8CString` + concat |
| `Caml_int64.*` | Custom Int64 class wrapper |
| `Caml_io.caml_ml_output` | Custom console implementation |

### 3. Module System

Support both ES6 modules and CommonJS:

```cpp
class ModuleLoader {
public:
    // Resolve module path
    std::optional<std::filesystem::path> resolve(
        const std::string& specifier,
        const std::filesystem::path& referrer
    );
    
    // Load and evaluate module
    JSValueRef load(JSContextRef ctx, const std::filesystem::path& path);
    
    // ES6 module hooks
    JSValueRef importMeta(JSContextRef ctx, const std::string& url);
    JSValueRef dynamicImport(JSContextRef ctx, const std::string& specifier);
};
```

### 4. Value Conversion

Bidirectional conversion between ReScript/OCaml types and JSC types:

```cpp
class ValueConverter {
public:
    // To JSC
    static JSValueRef toJS(JSContextRef ctx, int32_t value);
    static JSValueRef toJS(JSContextRef ctx, double value);
    static JSValueRef toJS(JSContextRef ctx, const std::string& value);
    static JSValueRef toJS(JSContextRef ctx, bool value);
    static JSValueRef toJS(JSContextRef ctx, std::nullptr_t);
    
    // From JSC
    static int32_t toInt32(JSContextRef ctx, JSValueRef value);
    static double toDouble(JSContextRef ctx, JSValueRef value);
    static std::string toString(JSContextRef ctx, JSValueRef value);
    static bool toBool(JSContextRef ctx, JSValueRef value);
    
    // Special ReScript types
    static JSValueRef int64ToJS(JSContextRef ctx, int64_t value);
    static int64_t jsToInt64(JSContextRef ctx, JSValueRef value);
};
```

## Implementation Phases

### Phase 1: Foundation (Weeks 1-2)

**Goals**: Basic JSC integration and runtime initialization

- [ ] Set up CMake build system with JSC detection
- [ ] Create basic `Runtime` class with JSC context management
- [ ] Implement value conversion utilities
- [ ] Add basic test harness
- [ ] CI setup (GitHub Actions)

**Deliverable**: Can execute simple JavaScript through JSC

```cpp
auto rt = resrt::Runtime::create({});
auto result = rt->execute("1 + 2");
assert(result.toInt32() == 3);
```

### Phase 2: Core Primitives (Weeks 3-4)

**Goals**: Implement essential Caml_* primitives

- [ ] `Caml_obj`: Object operations (dup, equal, tag)
- [ ] `Caml_array`: Array operations
- [ ] `Caml_curry`: Function currying
- [ ] `Caml_string`: String operations
- [ ] `Caml_exceptions`: Exception handling
- [ ] `Caml_io`: Console output

**Deliverable**: Can run compiled ReScript code that uses basic types

### Phase 3: Module System (Weeks 5-6)

**Goals**: Module loading and resolution

- [ ] CommonJS `require()` implementation
- [ ] ES6 module support (static imports)
- [ ] Module caching
- [ ] Path resolution algorithm
- [ ] Native module loading

**Deliverable**: Can load and execute multi-file ReScript projects

### Phase 4: Advanced Features (Weeks 7-8)

**Goals**: Complete runtime feature set

- [ ] `Caml_int64`: Full 64-bit integer support
- [ ] `Caml_float`: Float/Double operations
- [ ] `Caml_option`: Option type handling
- [ ] `Caml_result`: Result type handling
- [ ] `Belt` array runtime functions
- [ ] Promise/async support

**Deliverable**: Can run complex ReScript applications

### Phase 5: Platform Integration (Weeks 9-10)

**Goals**: Platform-specific bindings

- [ ] iOS framework target
- [ ] macOS framework target
- [ ] Swift bindings
- [ ] Example iOS/macOS apps
- [ ] Performance benchmarking

**Deliverable**: Reusable iOS/macOS frameworks

### Phase 6: Optimization & Polish (Weeks 11-12)

**Goals**: Production readiness

- [ ] Memory profiling and leak fixes
- [ ] Performance optimizations
- [ ] Complete test coverage
- [ ] Documentation
- [ ] npm package for runtime JS helpers

**Deliverable**: Production-ready v1.0

## Build System

```cmake
# CMakeLists.txt structure

cmake_minimum_required(VERSION 3.20)
project(resrt VERSION 0.1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Find JavaScriptCore
find_package(JavaScriptCore REQUIRED)

# Core library
add_library(resrt STATIC
    src/runtime/runtime.cpp
    src/primitives/caml_obj.cpp
    # ... other sources
)

target_link_libraries(resrt PUBLIC
    JavaScriptCore::JavaScriptCore
)

# Tests
enable_testing()
add_subdirectory(tests)

# Examples
add_subdirectory(examples)
```

## Key Technical Challenges

### 1. Int64 Support

JavaScript numbers are IEEE 754 doubles (53-bit precision). ReScript `int64` needs special handling:

```cpp
// Store as object with high/low bits or BigInt
class Int64 {
    // Option 1: Use BigInt when available
    static JSValueRef make(JSContextRef ctx, int64_t value) {
        // JSC 10.12+ supports BigInt
        if (JSCSupportsBigInt()) {
            return JSValueMakeNumberAsBigInt(ctx, value);
        }
        // Fallback: Object wrapper
        return makeObjectWrapper(ctx, value);
    }
};
```

### 2. Currying

ReScript functions are curried. The `Curry` module needs efficient implementation:

```cpp
// Fast path for common arities
JSValueRef curry1(JSContextRef ctx, JSObjectRef fn) {
    // Return as-is, already unary
    return fn;
}

JSValueRef curry2(JSContextRef ctx, JSObjectRef fn) {
    // Return a function that takes arg1, returns function taking arg2
    return JSObjectMakeFunctionWithCallback(ctx, nullptr, 
        [](auto ctx, auto func, auto thisObj, size_t argc, auto argv, auto exc) {
            // Implementation
        });
}
```

### 3. Exception Handling

Bridge JSC exceptions to ReScript exception format:

```cpp
JSValueRef callWithReScriptException(JSContextRef ctx, JSObjectRef fn, 
                                     size_t argc, JSValueRef argv[]) {
    JSValueRef exception = nullptr;
    auto result = JSObjectCallAsFunction(ctx, fn, nullptr, argc, argv, &exception);
    
    if (exception) {
        // Convert to ReScript exception format
        return convertToReScriptException(ctx, exception);
    }
    return result;
}
```

### 4. Memory Management

Match JSC GC with ReScript's expectations:

```cpp
// Use JSValueProtect/JSValueUnprotect for values that escape to ReScript
class ManagedValue {
public:
    ManagedValue(JSContextRef ctx, JSValueRef value) 
        : ctx_(ctx), value_(value) {
        JSValueProtect(ctx_, value_);
    }
    
    ~ManagedValue() {
        JSValueUnprotect(ctx_, value_);
    }
    
    // Disable copy, enable move
    ManagedValue(const ManagedValue&) = delete;
    ManagedValue(ManagedValue&& other) noexcept;
    
private:
    JSContextRef ctx_;
    JSValueRef value_;
};
```

## Testing Strategy

1. **Unit Tests**: Test individual primitives with GoogleTest
2. **Integration Tests**: Compile ReScript files, execute with resrt
3. **Conformance Tests**: Run against ReScript's official test suite
4. **Memory Tests**: Valgrind/ASan for leak detection
5. **Performance Tests**: Benchmark against Node.js baseline

## API Example

```cpp
#include <resrt/runtime.h>
#include <iostream>

int main() {
    // Create runtime
    auto rt = resrt::Runtime::create({
        .enable_console = true,
        .module_paths = {"./lib", "./node_modules"}
    });
    
    // Load compiled ReScript module
    auto result = rt->loadModule("./lib/es6/src/Main.mjs");
    
    // Or execute JS directly
    rt->execute(R"(
        console.log("Hello from ReScript Runtime!");
    )");
    
    // Access exported values
    auto global = rt->global();
    auto app = global.getObject("MyApp");
    auto main = app.getFunction("main");
    main.call({"arg1", "arg2"});
    
    return 0;
}
```

## Swift Bindings

```swift
import ReScriptRuntime

let runtime = try ReScriptRuntime()
try runtime.loadModule(path: "./app.mjs")

// Call ReScript functions from Swift
let result = try runtime.global
    .getObject("MyApp")
    .getFunction("calculate")
    .call(42, 100)

print(result.intValue)  // 142
```

## Dependencies

- **CMake** >= 3.20
- **C++20** compatible compiler
- **JavaScriptCore**:
  - macOS: System framework
  - iOS: System framework
  - Linux: `webkit2gtk-4.0` or `javascriptcoregtk-4.0`
  - Windows: WebKit build or vcpkg

## Future Enhancements

1. **JIT Integration**: Leverage JSC's DFG/FTL JIT for hot paths
2. **WebAssembly**: Support for ReScript's experimental Wasm output
3. **Inspector Protocol**: Remote debugging support
4. **Snapshotting**: Precompile JS for faster startup
5. **Multi-context**: Isolated contexts for sandboxing

## References

- [JavaScriptCore C API Reference](https://developer.apple.com/documentation/javascriptcore)
- [ReScript Compiler Runtime](https://github.com/rescript-lang/rescript-compiler/tree/master/jscomp/runtime)
- [JavaScriptCore Source](https://github.com/WebKit/WebKit/tree/main/Source/JavaScriptCore)
- [Node.js on JSC](https://github.com/mceSystems/node-jsc)
