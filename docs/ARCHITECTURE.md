# resrt Architecture: Build vs Runtime

## The Key Insight

```
┌─────────────────────────────────────────────────────────────┐
│  BUILD PHASE          vs          RUNTIME PHASE             │
│                                                             │
│  OCaml Tools                      JavaScript Engine         │
│  ───────────                      ───────────────           │
│  • bsc.exe (OCaml binary)         • JavaScriptCore (JSC)    │
│  • Type inference                 • NOT Node.js!            │
│  • Compile .res → .bs.js          • Single binary (200KB)   │
│  • Needs Node.js installed        • No dependencies         │
└─────────────────────────────────────────────────────────────┘
```

## Build Phase (OCaml)

### What Happens
```bash
$ resrt build my-project
# or
$ npx rescript build
```

1. **Parse** `.res` files with OCaml parser
2. **Type check** using OCaml's type inference
3. **Generate** `.bs.js` JavaScript files
4. **Emit** calls to `Caml_*` runtime functions

### Tools Used
| Tool | Language | Purpose |
|------|----------|---------|
| `bsc.exe` | OCaml | Main compiler (9MB) |
| `rescript.exe` | OCaml | Build orchestrator |
| `ninja.exe` | C++ | Incremental builds |
| `bsb_helper.exe` | OCaml | Build scripts |

### Requirements
- Node.js installed
- `npm install rescript` (or global)

## Runtime Phase (JavaScript)

### What Happens
```bash
$ resrt my-project/src/Main.bs.js
```

1. **Load** `.bs.js` file
2. **Execute** JavaScript in JavaScriptCore (JSC)
3. **Intercept** calls to `Caml_*` modules
4. **Implement** OCaml primitives in Nim

### Tools Used
| Tool | Language | Purpose |
|------|----------|---------|
| `resrt` | Nim | Runtime + JSC bindings |
| JavaScriptCore | C | Apple's JS engine |

### Requirements
- Just the `resrt` binary!
- No Node.js needed
- No npm needed

## Why This Split?

### OCaml for Build
- **Type system**: OCaml's inference is proven and sound
- **Correctness**: 30+ years of compiler engineering
- **Ecosystem**: Reuses BuckleScript/ReScript tooling

### JavaScript for Runtime
- **Portability**: Single binary, no install
- **Startup speed**: 7ms vs Node's 46ms
- **Size**: 200KB vs Node's 80MB

## The Flow

```
Developer writes:        let x = Int64.of_int(42)
                              ↓
                    ┌─────────────────────┐
                    │   ReScript Build    │  ← OCaml bsc.exe
                    │   (need Node.js)    │
                    └─────────────────────┘
                              ↓
Generated JavaScript:   var Caml_int64 = require("caml_int64");
                        var x = Caml_int64.of_int(42);
                              ↓
                    ┌─────────────────────┐
                    │   resrt Runtime     │  ← Nim + JSC
                    │   (no Node.js!)     │
                    └─────────────────────┘
                              ↓
Our implementation:    proc camlInt64OfInt(...)
                          return [n, 0]
                              ↓
                        OUTPUT
```

## Comparison

| Aspect | Build | Runtime |
|--------|-------|---------|
| Language | OCaml | Nim + JavaScript |
| Engine | Native binary | JavaScriptCore |
| Input | `.res` files | `.bs.js` files |
| Output | `.bs.js` files | Program execution |
| Dependencies | Node.js | None (self-contained) |
| Size | ~12MB (rescript pkg) | ~200KB (resrt binary) |

## Summary

**Build = OCaml compiler** (complex, external dependency)
**Runtime = Our resrt** (simple, single binary)

The beauty is: once you've built your `.bs.js` files, you can run them anywhere with just the `resrt` binary - no Node.js installation required!

```bash
# On build machine (needs Node.js):
npm install rescript
rescript build

# On production machine (just needs resrt):
./resrt dist/main.bs.js
```
