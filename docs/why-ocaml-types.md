# Why Does ReScript Use OCaml Runtime Types?

## The Short Answer

**ReScript IS OCaml** - it just compiles to JavaScript instead of native code.

## The Full Story

### 1. ReScript's Heritage

```
OCaml (1987)
    ↓
BuckleScript (2016) - OCaml to JS compiler
    ↓
ReasonML (2017) - Alternative syntax
    ↓
ReScript (2020) - Rebranded BuckleScript with new syntax
```

ReScript is essentially:
- **OCaml's type system** (sound, inferred, powerful)
- **OCaml's runtime semantics** (how values are represented)
- **JavaScript as the compilation target** (instead of native code)

### 2. Why OCaml Types in Generated JS?

When ReScript compiles to JavaScript, it needs to maintain OCaml semantics:

```rescript
// ReScript source
let x = Int64.of_int(42)
let y = Int64.add(x, Int64.one)
```

```javascript
// Generated JavaScript
var Caml_int64 = require("rescript/lib/js/caml_int64.js");

var x = [
  0,   // low 32 bits
  42   // high 32 bits (sign extended)
];

var y = Caml_int64.add(x, Caml_int64.one);
```

The `Caml_int64` module exists because:

1. **JavaScript has no native int64** - Numbers are IEEE 754 doubles (53-bit precision)
2. **OCaml has int64** - We must emulate it with a pair of int32s
3. **The operations must match OCaml semantics** - Bitwise, overflow, etc.

### 3. Type Mapping Examples

| OCaml Type | JavaScript Representation | Why? |
|------------|---------------------------|------|
| `int` | Number | Direct mapping (31/32-bit) |
| `int64` | `[low, high]` | JS numbers lose precision above 2^53 |
| `int32` | Number | Fits exactly in JS |
| `char` | Number | ASCII code |
| `array` | Array + length | OCaml arrays are fixed-size |
| `list` | Object `{hd, tl}` | Linked list structure |
| `option` | `undefined` / value | Nullable optimization |
| `exception` | Special object | Stack traces, pattern matching |

### 4. Why Not Use Native JS Types?

#### Option A: Pure JS Types (Hypothetical)

```javascript
// If ReScript used native JS types:
let x = 42n;  // BigInt for int64
let arr = [1, 2, 3];  // Native array
```

**Problems:**
- ❌ `BigInt` is incompatible with `Number` (can't mix operations)
- ❌ JS arrays are dynamic - OCaml arrays are fixed
- ❌ Performance characteristics differ
- ❌ Breaks OCaml's strict type soundness

#### Option B: OCaml Runtime (What ReScript Does)

```javascript
// Actual ReScript output:
var Caml_int64 = require("caml_int64");

// Predictable, matching OCaml semantics
var x = Caml_int64.of_int(42);
var y = Caml_int64.add(x, Caml_int64.one);
```

**Benefits:**
- ✅ Matches OCaml behavior exactly
- ✅ Predictable performance
- ✅ Type soundness maintained
- ✅ Cross-platform consistency

### 5. What We're Actually Doing

Our runtime (`resrt`) implements the **OCaml runtime in JavaScript**:

```
ReScript Source
       ↓
   ReScript Compiler (bsc.exe - OCaml binary!)
       ↓
Generated JS + Calls to OCaml Runtime (Caml_* modules)
       ↓
   Our Implementation (primitives.nim)
       ↓
   JavaScriptCore Execution
```

We implement primitives like:

```nim
# Caml_int64.add in Nim/JSC
proc camlInt64Add(...): JSValueRef =
  # Extract [low, high] from both args
  # Do 64-bit arithmetic
  # Return new [low, high] pair
```

### 6. The Alternative: ReScript Core

ReScript is actually moving toward **less OCaml dependency** with `@rescript/core`:

```rescript
// Old (OCaml style)
let arr = Belt.Array.make(10, 0)
let x = Int64.add(a, b)

// New (JavaScript style with Core)
let arr = Array.make(10, 0)  // Uses native JS arrays!
// Int64 still needed for 64-bit math
```

But even Core uses the OCaml runtime for:
- Int64 operations
- Exceptions
- Some array operations (for compatibility)

### 7. Summary

| Question | Answer |
|----------|--------|
| Why `Caml_*` modules? | ReScript IS OCaml with JS output |
| Why not native JS? | OCaml semantics require specific representations |
| Will this change? | Slowly - ReScript Core reduces dependencies |
| Do we need all of them? | Currently yes, for full compatibility |

### 8. The Runtime's Job

Our runtime bridges the gap:

```
ReScript wants:  OCaml int64, arrays, exceptions
JavaScript has:  Double, dynamic arrays, Error objects
resrt provides:  OCaml-compatible implementations
```

Without these mappings, ReScript programs would:
- Lose precision on large integers
- Have different array behavior
- Fail to catch exceptions properly
- Behave differently than in native OCaml

**That's why we map OCaml types!** 🎯
