# resrt - ReScript Runtime via QuickJS

A lightweight backend runtime for ReScript that uses QuickJS instead of V8/Node.js or JavaScriptCore.

## Features

- **Small**: ~1.4MB single binary (vs 80MB Node.js)
- **Fast**: 2x faster cold start than Node.js
- **Self-contained**: QuickJS embedded (no external JS engine needed)
- **ES Modules**: Full import/export support
- **HTTP**: Built-in client and server APIs
- **File System**: Promise-based async file operations
- **Bytecode Caching**: 40% faster subsequent runs

## Architecture

```
ReScript (.res) → ReScript Compiler → JavaScript (.bs.js)
                                            ↓
                                    resrt Runtime (Nim)
                                            ↓
                                   QuickJS Engine (embedded)
```

## Building

### Prerequisites

- Nim 2.0+
- C compiler (clang/gcc)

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
./resrt app.js

# Run ES Module
./resrt app.mjs

# Execute inline code
./resrt -e "console.log('Hello, World!')"
```

## HTTP Server Example

```javascript
// server.mjs
const server = http.createServer((req) => {
  console.log(`${req.method} ${req.url}`);
  
  if (req.url === '/hello') {
    return {
      statusCode: 200,
      body: JSON.stringify({ message: 'Hello!' }),
      contentType: 'application/json'
    };
  }
  
  return { statusCode: 404, body: 'Not Found' };
});

server.listen(3000, () => {
  console.log('Server running at http://localhost:3000/');
});
```

## HTTP Client Example

```javascript
// fetch.mjs
const response = await fetch('https://api.github.com/users/github');
const data = await response.json();
console.log(data.login);
```

## File System Example

```javascript
// Using sync API
const content = fs.readFileSync('file.txt');
fs.writeFileSync('output.txt', 'Hello World');

// Using Promise-based async API
const data = await fs.promises.readFile('file.txt');
await fs.promises.writeFile('output.txt', 'Hello World');
```

## Project Structure

```
resrt/
├── src/
│   ├── resrt.nim           # Main entry point
│   └── resrt/
│       ├── jsc.nim         # QuickJS FFI bindings
│       ├── runtime.nim     # High-level runtime API
│       ├── primitives.nim  # ReScript primitive implementations
│       ├── fs.nim          # File system API
│       ├── http.nim        # HTTP client (fetch, http.get/post/put/delete)
│       └── http_server.nim # HTTP server API
├── examples/               # Example programs
│   ├── rescript-project/   # ReScript project example
│   └── server.mjs          # HTTP server example
└── resrt.nimble           # Nim package config
```

## Roadmap

### Phase 1: Core Runtime ✅
- [x] QuickJS integration with embedded engine
- [x] ES Modules support (import/export)
- [x] Console API
- [x] Promise/async support

### Phase 2: Standard Library ✅
- [x] File system API (sync + async promises)
- [x] HTTP client (fetch API)
- [x] HTTP server (createServer API)

### Phase 3: Performance & Polish
- [x] Bytecode caching (40% faster subsequent runs)
- [ ] HTTPS/SSL support improvements
- [ ] Process API
- [ ] More Belt.* modules

## Why QuickJS?

- **Small**: ~1MB embedded engine
- **Fast**: Excellent startup time
- **Complete**: ES2020 support, including modules and async/await
- **Portable**: Pure C, runs everywhere
- **Embeddable**: Easy integration

## Why Nim?

- **C interop**: Direct access to QuickJS C API
- **Small binaries**: Compiles to small, fast native code
- **Memory safety**: GC + compile-time checks
- **Productivity**: Expressive, Python-like syntax
- **Metaprogramming**: Easy to generate bindings

## License

MIT
