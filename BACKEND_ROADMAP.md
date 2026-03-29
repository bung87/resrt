# resrt Backend Runtime Roadmap

Goal: Build a lightweight, production-ready backend runtime for ReScript that compiles to smaller, faster binaries than Node.js.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    ReScript Source (.res)                        │
└──────────────────────┬──────────────────────────────────────────┘
                       │ compile (bundled)
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│              ReScript Compiler (OCaml, bundled)                  │
│              Generates: .bs.js + metadata                        │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│              resrt Backend Runtime (this project)                │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐          │
│  │  HTTP    │ │   FS     │ │  Process │ │  Async   │          │
│  │ Server   │ │   I/O    │ │   API    │ │ Runtime  │          │
│  └────┬─────┘ └────┬─────┘ └────┬─────┘ └────┬─────┘          │
│       └─────────────┴─────────────┴─────────────┘               │
│                          │                                       │
│              ┌───────────┴───────────┐                          │
│              │  JavaScriptCore (JSC) │                          │
│              └───────────────────────┘                          │
└─────────────────────────────────────────────────────────────────┘
```

## Phase 1: Core Runtime (Weeks 1-2) ✅ DONE
- [x] JSC integration
- [x] Caml_* primitives
- [x] Value type system
- [x] Basic module loading
- [x] Console API

## Phase 2: Async Foundation (Weeks 3-4)
- [ ] Promise support
- [ ] Event loop integration
- [ ] Async/await transpilation support
- [ ] Callback queue

## Phase 3: File System (Weeks 5-6)
- [ ] Synchronous I/O
- [ ] Asynchronous I/O
- [ ] Path operations
- [ ] Directory operations
- [ ] File watching

## Phase 4: HTTP Server (Weeks 7-8)
- [ ] HTTP/1.1 server
- [ ] Request/Response objects
- [ ] Routing primitives
- [ ] WebSocket support
- [ ] HTTP/2 (future)

## Phase 5: Process & System (Weeks 9-10)
- [ ] Environment variables
- [ ] Process arguments
- [ ] Child process spawning
- [ ] Signal handling
- [ ] Exit codes

## Phase 6: Module System (Weeks 11-12)
- [ ] npm package resolution
- [ ] node_modules lookup
- [ ] Native addon loading (N-API compatible)
- [ ] Module caching

## Phase 7: Database & Network (Weeks 13-14)
- [ ] TCP sockets
- [ ] UDP sockets
- [ ] TLS/SSL
- [ ] Database drivers (PostgreSQL, SQLite)

## Phase 8: Production Features (Weeks 15-16)
- [ ] Cluster mode
- [ ] Worker threads
- [ ] Memory profiling
- [ ] CPU profiling
- [ ] Inspector/debugger protocol

## API Design

### File System API
```rescript
// Fs.res - Node.js-compatible
@module("resrt:fs")
external readFileSync: (string, ~options: {encoding: string}=?) => string = "readFileSync"

@module("resrt:fs")
external readFile: (string, (Js.Null.t<Js.Exn.t>, string) => unit) => unit = "readFile"

@module("resrt:fs")
external writeFileSync: (string, string) => unit = "writeFileSync"

@module("resrt:fs")  
external existsSync: string => bool = "existsSync"
```

### HTTP Server API
```rescript
// Http.res - Express-like
@module("resrt:http")
type server

type request = {
  method: string,
  url: string,
  headers: Js.Dict.t<string>,
}

type response = {
  statusCode: int,
  setHeader: (string, string) => unit,
  end: string => unit,
}

@module("resrt:http")
external createServer: ((request, response) => unit) => server = "createServer"

@module("resrt:http")
external listen: (server, int, unit => unit) => unit = "listen"
```

### Process API
```rescript
// Process.res
@module("resrt:process")
external env: Js.Dict.t<string> = "env"

@module("resrt:process")
external argv: array<string> = "argv"

@module("resrt:process")
external exit: int => unit = "exit"

@module("resrt:process")
external cwd: unit => string = "cwd"
```

## Benchmarks to Target

### Hello World HTTP Server
| Runtime | Binary Size | Cold Start | Memory (idle) | RPS |
|---------|-------------|------------|---------------|-----|
| Node.js | 85MB | 120ms | 45MB | 45k |
| Deno | 65MB | 80ms | 35MB | 50k |
| Bun | 55MB | 40ms | 30MB | 70k |
| **resrt** | **<10MB** | **<20ms** | **<15MB** | **60k** |

### Serverless Function
| Runtime | Cold Start | Memory | Init Time |
|---------|------------|--------|-----------|
| Node.js | 200ms | 128MB | 150ms |
| Python | 180ms | 128MB | 100ms |
| **resrt** | **<50ms** | **64MB** | **<30ms** |

## Target Use Cases

1. **Serverless/Edge Functions**
   - AWS Lambda
   - Cloudflare Workers
   - Vercel Edge Functions
   
2. **Microservices**
   - Containerized services
   - Sidecar patterns
   - API gateways

3. **IoT & Embedded**
   - Resource-constrained devices
   - Edge computing
   - Smart devices

4. **iOS/macOS Backend**
   - App-embedded servers
   - Local network services
   - Offline-first architectures

## Implementation Priorities

### P0 (Must Have)
- Async/Promise support
- File system I/O
- HTTP server
- Environment variables
- Process arguments

### P1 (Should Have)
- npm module loading
- HTTP client
- TCP sockets
- Child processes

### P2 (Nice to Have)
- WebSocket server
- Database drivers
- HTTP/2
- Cluster mode

### P3 (Future)
- WebAssembly support
- Native addon API
- JIT optimization
- TypeScript support

## Success Criteria

1. **Size**: <10MB single binary
2. **Performance**: 2x faster cold start than Node.js
3. **Compatibility**: Run 90% of pure ReScript code
4. **Ecosystem**: npm install works for pure JS packages
5. **Production**: Graceful shutdown, logging, metrics

## Resources Needed

- 3-4 engineers for 4 months
- Or 1 engineer for 12-16 months
- Community contributions for bindings

## First Steps

1. ✅ Core runtime (DONE)
2. Add Promise/async support
3. Implement Fs module
4. Implement Http module
5. Create example REST API
6. Benchmark against Node.js

Ready to start with Phase 2?
