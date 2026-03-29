# ReScript Runtime Architecture

## Runtime Primitive Mapping

### Caml_obj Module

ReScript's object operations handle variant types, records, and tuples.

```javascript
// Generated ReScript code looks like:
var x = Caml_obj.caml_obj_dup({ x: 1, y: 2 });
var eq = Caml_obj.caml_obj_equal(a, b);
```

Implementation strategy:
- `caml_obj_dup`: Deep copy using JSC object iteration
- `caml_obj_equal`: Deep equality comparison
- `caml_obj_tag`: Access variant tag via hidden property

### Caml_array Module

Array operations optimized for ReScript's immutable arrays.

```javascript
// ReScript array operations
var arr = Caml_array.caml_make_vect(10, 0);
var sub = Caml_array.caml_array_sub(arr, 0, 5);
var concat = Caml_array.caml_array_concat([arr1, arr2]);
```

Implementation uses JSC's native array operations where possible.

### Caml_curry Module

Currying is fundamental to ReScript's function model.

```javascript
// Arity-specific curry helpers
Curry._1(fn, a)      // Apply 1 arg
Curry._2(fn, a, b)   // Apply 2 args
Curry._3(fn, a, b, c)// Apply 3 args
```

Implementation uses optimized native closures.

### Caml_exceptions Module

Exception handling with proper stack traces.

```javascript
try {
    Caml_exceptions.caml_raise({ RE_EXN_ID: "MyException" });
} catch (e) {
    // Handle
}
```

## Memory Model

### JSC Value Types

| ReScript Type | JSC Representation | Notes |
|--------------|-------------------|-------|
| `int` | `kJSTypeNumber` | 32-bit signed |
| `float` | `kJSTypeNumber` | IEEE 754 double |
| `string` | `kJSTypeString` | UTF-8/UTF-16 |
| `bool` | `kJSTypeBoolean` | |
| `unit` | `kJSTypeUndefined` | |
| `option` | Object/null | `{ _0: value }` or `null` |
| `variant` | Object | `{ TAG: n, _0: ..., _1: ... }` |
| `array` | `kJSTypeObject` (array) | |
| `list` | Object (custom) | Linked list structure |
| `int64` | BigInt or Object | Platform dependent |

### Garbage Collection Integration

JSC uses mark-and-sweep GC. ReScript values are roots when:
1. Stored in OCaml heap (via custom blocks)
2. Passed to ReScript functions
3. Returned to host application

Use `JSValueProtect`/`JSValueUnprotect` for GC safety.

## Module Resolution

### Algorithm

```
resolve(specifier, referrer)
  1. If specifier starts with './' or '../':
     - Resolve relative to referrer directory
     - Try extensions: .mjs, .js, .cjs, /index.mjs...
  
  2. If specifier is bare module:
     - Look in node_modules near referrer
     - Walk up directory tree
     - Read package.json "exports" or "main"
  
  3. Return resolved path or null
```

### Caching

Modules are cached by resolved path:
- ES modules: Singleton namespace object
- CommonJS: `module.exports` value

## Performance Considerations

### Hot Paths

1. **Curry application**: Inline small arities
2. **Array operations**: Use JSC native methods
3. **Property access**: Cache property names as JSStringRef
4. **Int64 operations**: Optimize for BigInt path

### Optimizations

```cpp
// Property name caching
class PropertyCache {
    std::unordered_map<std::string, JSStringRef> names_;
    
    JSStringRef get(const std::string& name) {
        auto it = names_.find(name);
        if (it != names_.end()) return it->second;
        
        auto jsstr = JSStringCreateWithUTF8CString(name.c_str());
        names_[name] = jsstr;
        return jsstr;
    }
};
```

## Security Model

### Sandboxing

By default, runtime has no access to:
- File system (except via explicit module loader)
- Network
- Environment variables
- Native code (except registered modules)

### Capability Grants

```cpp
runtime.enableCapability(Capability::FileSystem, {
    .allow_read = {"./data/*"},
    .allow_write = false
});
```

## Debugging Support

### Console API

Implement standard console methods:
- `console.log`
- `console.error`
- `console.warn`
- `console.info`
- `console.debug`
- `console.trace`
- `console.time/timeEnd`
- `console.group/groupEnd`

### Inspector Protocol (Future)

Support JSC's remote inspector for:
- Breakpoints
- Step debugging
- Heap profiling
- Console evaluation

## Platform Differences

### macOS/iOS

- Use system JavaScriptCore.framework
- Link with `-framework JavaScriptCore`
- Available on all Apple platforms

### Linux

- Use webkit2gtk-4.0 or javascriptcoregtk-4.0
- Requires: `sudo apt install libjavascriptcoregtk-4.0-dev`

### Windows

- Build WebKit from source or use vcpkg
- Alternative: Use prebuilt WebKit binaries
