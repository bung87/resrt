# ReScript Runtime Integration Example

This example demonstrates compiling ReScript source files and executing them with the `resrt` runtime via JavaScriptCore.

## Project Structure

```
rescript-project/
├── Makefile          # Build automation
├── rescript.json     # ReScript compiler config
├── package.json      # npm dependencies
├── src/
│   ├── Hello.res        # Basic hello world
│   ├── Math.res         # Math operations (recursion)
│   ├── Data.res         # Arrays, records, variants
│   ├── OptionResult.res # Option and Result types
│   └── Main.res         # Main test suite
```

## Quick Start

### 1. Install Dependencies

```bash
cd examples/rescript-project
npm install
```

### 2. Build resrt (if not already built)

```bash
cd ../..
mkdir -p build && cd build
cmake ..
make -j4
```

### 3. Build & Run

```bash
cd examples/rescript-project
make run
```

## Available Commands

```bash
# Build all ReScript files
make build

# Run all tests
make test

# Run individual files
make run-hello
make run-math
make run-data
make run-option
make run-main

# Clean generated files
make clean

# Quick build + run
make quick

# Debug: Show generated JavaScript
make debug-Hello
```

## How It Works

### 1. Compile ReScript to JavaScript

```bash
npx rescript build
```

This generates `.bs.js` files from `.res` sources using the ReScript compiler.

### 2. Execute with resrt

```bash
../../build/examples/rescript_exec src/Main.bs.js
```

The `resrt` runtime loads the compiled JavaScript and executes it using JavaScriptCore, providing:
- `Caml_*` primitive implementations
- `Belt_*` standard library functions
- CommonJS `require()` and `exports` support

## Supported ReScript Features

### ✅ Working
- Basic functions and arithmetic
- Arrays (map, reduce, etc.)
- Records
- Variants and pattern matching
- Options
- Recursion (factorial, fibonacci)
- Curried functions

### ⚠️ Limited
- Result types (custom implementation)
- Int32 operations (div, mod)

### ❌ Not Yet Supported
- Async/await
- Promises
- External bindings beyond basic Belt modules

## Adding New Primitives

If ReScript generates code that uses an unsupported primitive:

1. **Check the error message**:
```
JavaScript Error: ReferenceError: Can't find variable: Caml_something
```

2. **Add the primitive to runtime.cpp** in the `RequireCallback` function:
```cpp
if (module_name.find("caml_something") != std::string::npos) {
    JSObjectRef caml_something = JSObjectMake(ctx, nullptr, nullptr);
    // Add functions...
    return caml_something;
}
```

3. **Rebuild and test**:
```bash
cd build && make -j4
```

## Example Output

```
=== ReScript Runtime Test Suite ===

1. Testing basic functions:
   Hello, ReScript!

2. Testing math operations:
  Sum: 15

3. Testing arrays:
  Original: 1,2,3,4,5
  Mapped (x*2): 2,4,6,8,10

4. Testing records:
  Point: (10, 20) 

5. Testing pattern matching:
  Color: Green

6. Testing options:
  Got value: 42

7. Testing curried functions:
  add5(10) = 15

=== All tests completed! ===
```

## Troubleshooting

### "resrt not built" error

Make sure you've built the resrt project:
```bash
cd ../..
mkdir -p build && cd build
cmake ..
make -j4
```

### "Can't find variable: require"

Make sure `rescript.json` has `"module": "commonjs"` (not `esmodule`).

### Missing primitives

If you see errors like `Caml_XXX is not defined`, you need to add that primitive to the runtime. Check the existing implementations in `src/runtime/runtime.cpp` as examples.

## Next Steps

To extend this integration:

1. **Add more Belt modules** - Array, List, Option, Result, etc.
2. **Add async support** - Promises, async/await
3. **Better module resolution** - Support for npm packages
4. **Source maps** - Debug ReScript source instead of generated JS
