# resrt - ReScript Runtime via JavaScriptCore

A lightweight backend runtime for ReScript that uses JavaScriptCore (JSC) instead of V8/Node.js.

## Status

⚠️ **Work in Progress** - Rewriting from C++ to Nim

The C++ implementation is preserved in the `cpp` branch.

## Goals

- **Small**: <10MB single binary (vs 80MB Node.js)
- **Fast**: 2x faster cold start than Node.js
- **Compatible**: Run ReScript code with full stdlib support
- **Native**: Uses system JavaScriptCore (macOS/iOS/Linux)

## Architecture

```
ReScript (.res) → ReScript Compiler → JavaScript (.bs.js)
                                            ↓
                                    resrt Runtime (Nim)
                                            ↓
                              JavaScriptCore (JSC) Engine
```

## Building

### Prerequisites

- Nim 2.0+
- JavaScriptCore (system library on macOS/iOS, install `libjavascriptcoregtk-4.0-dev` on Linux)

### Compile

```bash
nimble build
```

### Run Tests

```bash
nimble test
```

## Usage

```bash
# Run ReScript file (compiles if needed)
./resrt app.res

# Run JavaScript file
./resrt app.bs.js

# Execute inline code
./resrt -e "console.log('Hello, World!')"
```

## Project Structure

```
resrt/
├── src/
│   ├── resrt.nim           # Main entry point
│   └── resrt/
│       ├── jsc.nim         # JavaScriptCore C bindings
│       ├── runtime.nim     # High-level runtime API
│       └── primitives.nim  # ReScript primitive implementations
├── tests/
│   └── test_basic.nim      # Unit tests
├── examples/               # Example programs
└── resrt.nimble           # Nim package config
```

## Roadmap

See [BACKEND_ROADMAP.md](BACKEND_ROADMAP.md) for detailed plans.

### Phase 1: Core Runtime ✅
- [x] JSC bindings
- [x] Value type system
- [x] Console API

### Phase 2: Primitives (In Progress)
- [ ] Caml_obj (object operations)
- [ ] Caml_array (array operations)
- [ ] Caml_string (string operations)
- [ ] Belt.* modules

### Phase 3: Backend APIs
- [ ] File system I/O
- [ ] HTTP server
- [ ] Async/Promise support
- [ ] Process API

## Why Nim?

- **C interop**: Direct access to JavaScriptCore C API
- **Small binaries**: Compiles to small, fast native code
- **Memory safety**: GC + compile-time checks
- **Productivity**: Expressive, Python-like syntax
- **Metaprogramming**: Easy to generate bindings

## License

MIT
