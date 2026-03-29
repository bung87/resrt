#include "resrt/primitives.h"
#include <cstring>

namespace resrt {
namespace primitives {

// Helper to check if value is a number
static bool isNumber(JSContextRef ctx, JSValueRef value) {
    return JSValueGetType(ctx, value) == kJSTypeNumber;
}

// Helper to check if value is a string
static bool isString(JSContextRef ctx, JSValueRef value) {
    return JSValueGetType(ctx, value) == kJSTypeString;
}

// Deep copy of a value
Value caml_obj_dup(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::undefined(ctx);
    }
    
    JSValueRef obj = args[0].jsValue();
    
    // For primitives, return as-is
    if (!JSValueIsObject(ctx, obj)) {
        return args[0];
    }
    
    JSObjectRef src = JSValueToObject(ctx, obj, nullptr);
    
    // Handle arrays
    if (JSValueIsArray(ctx, obj)) {
        uint32_t length = JSObjectGetTypedArrayLength(ctx, src, nullptr);
        JSObjectRef dst = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
        
        for (uint32_t i = 0; i < length; i++) {
            JSValueRef item = JSObjectGetPropertyAtIndex(ctx, src, i, nullptr);
            // Recursively dup (simplified - should handle circular refs)
            Value dupped = caml_obj_dup(ctx, this_obj, {Value(ctx, item)});
            JSObjectSetPropertyAtIndex(ctx, dst, i, dupped.jsValue(), nullptr);
        }
        
        return Value(ctx, dst);
    }
    
    // Handle regular objects
    JSObjectRef dst = JSObjectMake(ctx, nullptr, nullptr);
    
    // Copy properties
    JSPropertyNameArrayRef props = JSObjectCopyPropertyNames(ctx, src);
    size_t count = JSPropertyNameArrayGetCount(props);
    
    for (size_t i = 0; i < count; i++) {
        JSStringRef prop = JSPropertyNameArrayGetNameAtIndex(props, i);
        JSValueRef value = JSObjectGetProperty(ctx, src, prop, nullptr);
        
        // Recursively dup
        Value dupped = caml_obj_dup(ctx, this_obj, {Value(ctx, value)});
        JSObjectSetProperty(ctx, dst, prop, dupped.jsValue(), kJSPropertyAttributeNone, nullptr);
    }
    
    JSPropertyNameArrayRelease(props);
    
    return Value(ctx, dst);
}

// Deep equality comparison
Value caml_obj_equal(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::fromBool(ctx, true);
    }
    
    JSValueRef a = args[0].jsValue();
    JSValueRef b = args[1].jsValue();
    
    // Use strict equality first
    bool result = JSValueIsStrictEqual(ctx, a, b);
    
    // If not strictly equal, do deep comparison for objects
    if (!result && JSValueIsObject(ctx, a) && JSValueIsObject(ctx, b)) {
        JSObjectRef obj_a = JSValueToObject(ctx, a, nullptr);
        JSObjectRef obj_b = JSValueToObject(ctx, b, nullptr);
        
        // Check if both arrays
        bool a_is_array = JSValueIsArray(ctx, a);
        bool b_is_array = JSValueIsArray(ctx, b);
        
        if (a_is_array && b_is_array) {
            uint32_t len_a = JSObjectGetTypedArrayLength(ctx, obj_a, nullptr);
            uint32_t len_b = JSObjectGetTypedArrayLength(ctx, obj_b, nullptr);
            
            if (len_a != len_b) {
                return Value::fromBool(ctx, false);
            }
            
            for (uint32_t i = 0; i < len_a; i++) {
                JSValueRef item_a = JSObjectGetPropertyAtIndex(ctx, obj_a, i, nullptr);
                JSValueRef item_b = JSObjectGetPropertyAtIndex(ctx, obj_b, i, nullptr);
                
                Value eq = caml_obj_equal(ctx, this_obj, {Value(ctx, item_a), Value(ctx, item_b)});
                if (!eq.toBool()) {
                    return Value::fromBool(ctx, false);
                }
            }
            return Value::fromBool(ctx, true);
        }
        
        // Deep object comparison
        JSPropertyNameArrayRef props_a = JSObjectCopyPropertyNames(ctx, obj_a);
        JSPropertyNameArrayRef props_b = JSObjectCopyPropertyNames(ctx, obj_b);
        
        size_t count_a = JSPropertyNameArrayGetCount(props_a);
        size_t count_b = JSPropertyNameArrayGetCount(props_b);
        
        if (count_a != count_b) {
            JSPropertyNameArrayRelease(props_a);
            JSPropertyNameArrayRelease(props_b);
            return Value::fromBool(ctx, false);
        }
        
        // Compare all properties
        for (size_t i = 0; i < count_a; i++) {
            JSStringRef prop = JSPropertyNameArrayGetNameAtIndex(props_a, i);
            
            // Check if b has this property
            if (!JSObjectHasProperty(ctx, obj_b, prop)) {
                JSStringRelease(prop);
                JSPropertyNameArrayRelease(props_a);
                JSPropertyNameArrayRelease(props_b);
                return Value::fromBool(ctx, false);
            }
            
            JSValueRef val_a = JSObjectGetProperty(ctx, obj_a, prop, nullptr);
            JSValueRef val_b = JSObjectGetProperty(ctx, obj_b, prop, nullptr);
            
            Value eq = caml_obj_equal(ctx, this_obj, {Value(ctx, val_a), Value(ctx, val_b)});
            if (!eq.toBool()) {
                JSStringRelease(prop);
                JSPropertyNameArrayRelease(props_a);
                JSPropertyNameArrayRelease(props_b);
                return Value::fromBool(ctx, false);
            }
            
            JSStringRelease(prop);
        }
        
        JSPropertyNameArrayRelease(props_a);
        JSPropertyNameArrayRelease(props_b);
        return Value::fromBool(ctx, true);
    }
    
    return Value::fromBool(ctx, result);
}

// Get variant tag
Value caml_obj_tag(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromInt32(ctx, 1000); // Object_tag
    }
    
    JSValueRef obj = args[0].jsValue();
    
    // For non-objects, return appropriate tag
    if (!JSValueIsObject(ctx, obj)) {
        if (JSValueIsNumber(ctx, obj)) return Value::fromInt32(ctx, 1000);
        if (JSValueIsString(ctx, obj)) return Value::fromInt32(ctx, 252); // String_tag
        return Value::fromInt32(ctx, 1000);
    }
    
    JSObjectRef o = JSValueToObject(ctx, obj, nullptr);
    
    // Check for TAG property (variant tag)
    JSStringRef tagName = JSStringCreateWithUTF8CString("TAG");
    if (JSObjectHasProperty(ctx, o, tagName)) {
        JSValueRef tag = JSObjectGetProperty(ctx, o, tagName, nullptr);
        JSStringRelease(tagName);
        return Value(ctx, tag);
    }
    JSStringRelease(tagName);
    
    // Check if array
    if (JSValueIsArray(ctx, obj)) {
        return Value::fromInt32(ctx, 0); // Array tag
    }
    
    return Value::fromInt32(ctx, 1000); // Object_tag
}

// Set variant tag
Value caml_obj_set_tag(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef obj = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    int32_t tag = args[1].toInt32();
    
    JSStringRef tagName = JSStringCreateWithUTF8CString("TAG");
    JSObjectSetProperty(ctx, obj, tagName, JSValueMakeNumber(ctx, tag),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(tagName);
    
    return Value::undefined(ctx);
}

// Truncate array/object
Value caml_obj_truncate(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef arr = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    int32_t new_size = args[1].toInt32();
    
    // In JS, we can set length for arrays
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSObjectSetProperty(ctx, arr, lengthName, JSValueMakeNumber(ctx, new_size),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(lengthName);
    
    return Value::undefined(ctx);
}

// Create forwarding pointer (for GC, not needed in JSC)
Value caml_obj_make_forward(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    // In JSC we don't need forwarding pointers due to GC
    // Just return the forwarded value
    return args[1];
}

} // namespace primitives
} // namespace resrt
