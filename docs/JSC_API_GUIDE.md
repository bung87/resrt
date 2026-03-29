# JavaScriptCore C API Quick Reference

## Core Types

```c
// Opaque types
JSContextRef          // Execution context
JSGlobalContextRef    // Global context (inherits from JSContextRef)
JSContextGroupRef     // Group for sharing objects between contexts

JSObjectRef           // JavaScript object
JSValueRef            // Any JavaScript value
JSStringRef           // JavaScript string
JSClassRef            // Custom class definition
```

## Context Management

```c
// Create context group (like VM)
JSContextGroupRef group = JSContextGroupCreate();

// Create global context
JSGlobalContextRef ctx = JSGlobalContextCreateInGroup(group, NULL);

// Get global object
JSObjectRef global = JSContextGetGlobalObject(ctx);

// Cleanup
JSGlobalContextRelease(ctx);
JSContextGroupRelease(group);
```

## Value Creation

```c
// Primitives
JSValueRef undefined = JSValueMakeUndefined(ctx);
JSValueRef null = JSValueMakeNull(ctx);
JSValueRef boolean = JSValueMakeBoolean(ctx, true);
JSValueRef number = JSValueMakeNumber(ctx, 3.14);

// String
JSStringRef str = JSStringCreateWithUTF8CString("hello");
JSValueRef js_str = JSValueMakeString(ctx, str);
JSStringRelease(str);

// Object
JSObjectRef obj = JSObjectMake(ctx, NULL, NULL);
```

## Property Access

```c
// Set property
JSStringRef prop = JSStringCreateWithUTF8CString("x");
JSObjectSetProperty(ctx, obj, prop, value, 
    kJSPropertyAttributeNone, NULL);
JSStringRelease(prop);

// Get property
JSValueRef value = JSObjectGetProperty(ctx, obj, prop, NULL);

// Has property
bool has = JSObjectHasProperty(ctx, obj, prop);

// Delete property
bool deleted = JSObjectDeleteProperty(ctx, obj, prop, NULL);

// Array index access
JSObjectSetPropertyAtIndex(ctx, arr, 0, value, NULL);
JSValueRef item = JSObjectGetPropertyAtIndex(ctx, arr, 0, NULL);
```

## Function Callbacks

```c
// Define callback
JSValueRef MyFunction(JSContextRef ctx, JSObjectRef function,
    JSObjectRef thisObject, size_t argumentCount,
    const JSValueRef arguments[], JSValueRef* exception) {
    
    // Access arguments
    for (size_t i = 0; i < argumentCount; i++) {
        JSValueRef arg = arguments[i];
        // Process...
    }
    
    return JSValueMakeUndefined(ctx);
}

// Create function
JSStringRef name = JSStringCreateWithUTF8CString("myFunc");
JSObjectRef func = JSObjectMakeFunctionWithCallback(ctx, name, MyFunction);
JSStringRelease(name);

// Set as global
JSObjectSetProperty(ctx, global, name, func, kJSPropertyAttributeNone, NULL);
```

## Custom Classes

```c
typedef struct {
    int data;
} MyPrivateData;

void MyFinalize(JSObjectRef object) {
    MyPrivateData* data = (MyPrivateData*)JSObjectGetPrivate(object);
    free(data);
}

JSObjectRef MyConstructor(JSContextRef ctx, JSObjectRef constructor,
    size_t argumentCount, const JSValueRef arguments[], 
    JSValueRef* exception) {
    
    MyPrivateData* data = malloc(sizeof(MyPrivateData));
    data->data = 42;
    
    JSObjectSetPrivate(constructor, data);
    return constructor;
}

// Define class
JSClassDefinition def = kJSClassDefinitionEmpty;
def.className = "MyClass";
def.attributes = kJSClassAttributeNone;
def.finalize = MyFinalize;
def.callAsConstructor = MyConstructor;

JSClassRef cls = JSClassCreate(&def);
JSObjectRef instance = JSObjectMake(ctx, cls, NULL);
JSClassRelease(cls);
```

## Exception Handling

```c
JSValueRef exception = NULL;
JSValueRef result = JSEvaluateScript(ctx, script, NULL, NULL, 1, &exception);

if (exception) {
    // Get error message
    JSStringRef msg = JSValueToStringCopy(ctx, exception, NULL);
    size_t size = JSStringGetMaximumUTF8CStringSize(msg);
    char* buffer = malloc(size);
    JSStringGetUTF8CString(msg, buffer, size);
    printf("Error: %s\n", buffer);
    free(buffer);
    JSStringRelease(msg);
}
```

## Typed Arrays

```c
// Create array buffer
JSObjectRef buffer = JSObjectMakeArrayBuffer(ctx, 1024, NULL);

// Create typed array view
JSObjectRef array = JSObjectMakeTypedArrayWithArrayBuffer(
    ctx, kJSTypedArrayTypeUint8Array, buffer, NULL);

// Access bytes (JSC 10.12+)
void* bytes = JSObjectGetTypedArrayBytesPtr(ctx, array, NULL);
size_t length = JSObjectGetTypedArrayLength(ctx, array, NULL);
```

## JSON

```c
// Parse JSON
JSStringRef json = JSStringCreateWithUTF8CString("{\"x\":1}");
JSValueRef value = JSValueMakeFromJSONString(ctx, json);
JSStringRelease(json);

// Stringify to JSON
JSStringRef json_out = JSValueCreateJSONString(ctx, value, 0, NULL);
size_t size = JSStringGetMaximumUTF8CStringSize(json_out);
char* buffer = malloc(size);
JSStringGetUTF8CString(json_out, buffer, size);
JSStringRelease(json_out);
```

## Memory Management

```c
// Protect from GC
JSValueProtect(ctx, value);

// Unprotect when done
JSValueUnprotect(ctx, value);

// Check type
JSType type = JSValueGetType(ctx, value);  // kJSTypeObject, etc.

// Check specific types
bool is_obj = JSValueIsObject(ctx, value);
bool is_arr = JSValueIsArray(ctx, value);
bool is_fn = JSObjectIsFunction(ctx, (JSObjectRef)value);
```

## Common Patterns

### Converting Values

```c
// Number to C double
double num = JSValueToNumber(ctx, value, NULL);

// Boolean to C bool
bool b = JSValueToBoolean(ctx, value);

// String to C string
JSStringRef str = JSValueToStringCopy(ctx, value, NULL);
size_t size = JSStringGetMaximumUTF8CStringSize(str);
char* cstr = malloc(size);
JSStringGetUTF8CString(str, cstr, size);
JSStringRelease(str);

// Object to C dictionary
JSPropertyNameArrayRef props = JSObjectCopyPropertyNames(ctx, obj);
size_t count = JSPropertyNameArrayGetCount(props);
for (size_t i = 0; i < count; i++) {
    JSStringRef prop = JSPropertyNameArrayGetNameAtIndex(props, i);
    JSValueRef value = JSObjectGetProperty(ctx, obj, prop, NULL);
    // Process...
}
JSPropertyNameArrayRelease(props);
```

### Calling Functions

```c
JSObjectRef func = ...;  // Get function object
JSValueRef args[2] = { arg1, arg2 };

JSValueRef exception = NULL;
JSValueRef result = JSObjectCallAsFunction(ctx, func, NULL, 2, args, &exception);

if (exception) {
    // Handle error
}
```

### Creating Arrays

```c
// Empty array
JSObjectRef arr = JSObjectMakeArray(ctx, 0, NULL, NULL);

// With values
JSValueRef values[3] = { val1, val2, val3 };
JSObjectRef arr = JSObjectMakeArray(ctx, 3, values, NULL);

// Push value
JSStringRef push_name = JSStringCreateWithUTF8CString("push");
JSValueRef push_val = JSObjectGetProperty(ctx, arr, push_name, NULL);
JSObjectRef push = JSValueToObject(ctx, push_val, NULL);
JSObjectCallAsFunction(ctx, push, arr, 1, &value, NULL);
JSStringRelease(push_name);
```

## Best Practices

1. **Always check for exceptions** after operations that can throw
2. **Release JSStringRef** after use to avoid memory leaks
3. **Use JSValueProtect** for values stored in C++ objects
4. **Cache property names** as JSStringRef to avoid repeated creation
5. **Use JSObjectGetPrivate/SetPrivate** to associate C++ data with JS objects
