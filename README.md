# ReScript Runtime for JavaScriptCore

A C++ runtime for executing ReScript-compiled JavaScript using Apple's JavaScriptCore (JSC) engine.

## Overview

This project provides a lightweight, embeddable runtime for ReScript applications that:
- Uses JavaScriptCore (JSC) instead of V8/Node.js
- Provides native implementations of ReScript runtime primitives (`Caml_*`)
- Supports ES6 and CommonJS modules
- Offers a clean C++ API for embedding

## Building

### Requirements

- CMake >= 3.20
- C++20 compiler (Clang, GCC, or MSVC)
- JavaScriptCore:
  - **macOS/iOS**: Included in system frameworks
  - **Linux**: `libjavascriptcoregtk-4.0-dev` (WebKitGTK)

### Build Steps

```bash
mkdir build && cd build
cmake ..
make -j$(nproc)
```

### macOS-specific

```bash
mkdir build && cd build
cmake .. -DCMAKE_OSX_DEPLOYMENT_TARGET=10.15
make -j$(sysctl -n hw.ncpu)
```

### Linux-specific

```bash
# Install dependencies (Ubuntu/Debian)
sudo apt-get install libjavascriptcoregtk-4.0-dev cmake

# Build
mkdir build && cd build
cmake ..
make -j$(nproc)
```

## Hello World

```cpp
#include <resrt/runtime.h>
#include <iostream>

int main() {
    // Create runtime
    auto runtime = resrt::Runtime::create({
        .enable_console = true
    });
    
    // Execute JavaScript
    auto result = runtime->execute("40 + 2");
    std::cout << "Result: " << result.toNumber() << std::endl;
    
    // Use console
    runtime->execute("console.log('Hello from JSC!')");
    
    return 0;
}
```

## Running Examples

```bash
# Hello World example
./build/examples/hello_world

# Execute a JS file
./build/examples/rescript_exec examples/test_script.js

# Execute inline code
./build/examples/rescript_exec -e "console.log('Hello!')"
```

## Architecture

```
┌─────────────────────────────────────┐
│     ReScript Source (.res)          │
└─────────────┬───────────────────────┘
              │ compile
              ▼
┌─────────────────────────────────────┐
│     Compiled JavaScript (.js)       │
└─────────────┬───────────────────────┘
              │ load
              ▼
┌─────────────────────────────────────┐
│  ReScript Runtime (this project)    │
│  ┌─────────┐ ┌─────────┐ ┌────────┐ │
│  │ Caml_*  │ │  Curry  │ │ Module │ │
│  │primitives│ │helpers │ │ Loader │ │
│  └────┬────┘ └────┬────┘ └───┬────┘ │
│       └───────────┴──────────┘       │
│                  │                   │
│       ┌─────────┴─────────┐          │
│       │  JSC C++ Bindings │          │
│       └─────────┬─────────┘          │
└─────────────────┼───────────────────┘
                  │
         ┌────────┴────────┐
         │  JavaScriptCore │
         │     Engine      │
         └─────────────────┘
```

## Implemented Primitives

### Caml_obj
- `caml_obj_dup` - Deep copy objects
- `caml_obj_equal` - Deep equality
- `caml_obj_tag` - Get variant tag
- `caml_obj_set_tag` - Set variant tag

### Caml_array
- `caml_array_sub` - Extract subarray
- `caml_array_concat` - Concatenate arrays
- `caml_make_vect` - Create initialized array
- `caml_array_blit` - Copy array range
- `caml_array_fill` - Fill array range

### Caml_curry
- `curry_1` through `curry_8` - Function currying helpers

### Caml_exceptions
- `caml_raise` - Raise exception
- `caml_failwith` - Raise Failure
- `caml_invalid_argument` - Raise Invalid_argument

### Caml_string
- `caml_string_concat` - Concatenate strings
- `caml_string_compare` - Compare strings
- `caml_string_equal` - String equality
- `caml_string_get` - Get character
- `caml_string_sub` - Extract substring

### Caml_float
- `caml_float_of_string` - Parse float
- `caml_int_of_float` - Float to int
- `caml_float_of_int` - Int to float
- `caml_classify_float` - Classify float value

### Caml_int64
- Basic operations (add, sub, mul, div, mod)
- Bitwise operations (and, or, xor, shifts)
- Conversions (int, float, string)

### Caml_io
- Basic console I/O primitives

## API Reference

### Runtime Creation

```cpp
auto runtime = resrt::Runtime::create({
    .enable_console = true,              // Enable console.log
    .module_paths = {"./lib"},           // Module search paths
    .es6_modules = true,                 // Enable ES6 modules
    .commonjs_modules = true             // Enable CommonJS
});
```

### Executing Code

```cpp
// Execute inline code
auto result = runtime->execute("1 + 1");

// Execute with source URL for errors
auto result = runtime->execute(code, "file.js");

// Load module file
auto exports = runtime->loadModule("./app.mjs");
```

### Working with Values

```cpp
auto val = runtime->execute("{ x: 1, y: 2 }");

// Type checking
if (val.isObject()) {
    auto obj = val.toObject();
    
    // Property access
    auto x = obj.get("x");
    std::cout << x.toNumber() << std::endl;
    
    // Set property
    obj.set("z", 3);
    obj.set("name", "test");
}
```

### Global Object

```cpp
auto global = runtime->global();

// Set global variable
global.set("myVar", 42);

// Get global variable
auto val = global.get("console");
```

## Project Structure

```
resrt/
├── include/resrt/          # Public headers
│   ├── runtime.h           # Main API
│   ├── module_loader.h     # Module system
│   └── primitives.h        # Primitive registry
├── src/
│   ├── runtime/            # Core runtime
│   ├── primitives/         # Caml_* implementations
│   └── modules/            # Module loader
├── examples/               # Example programs
├── tests/                  # Unit tests
└── docs/                   # Documentation
```

## Roadmap

- [x] Core JSC integration
- [x] Basic primitives (obj, array, curry, exceptions, string)
- [x] Console API
- [x] Module loader (basic)
- [ ] Full ES6 module support
- [ ] Int64 via BigInt
- [ ] Promise/async-await support
- [ ] iOS/macOS framework targets
- [ ] Swift bindings
- [ ] Inspector/debugger support

## License

MIT License
