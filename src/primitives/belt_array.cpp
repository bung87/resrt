#include "resrt/primitives.h"

namespace resrt {
namespace primitives {

// Belt.Array.map implementation
Value belt_array_map(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Object::createArray(ctx, 0);
    }
    
    JSValueRef exception = nullptr;
    JSObjectRef arr = JSValueToObject(ctx, args[0].jsValue(), &exception);
    if (exception || !arr) {
        return Object::createArray(ctx, 0);
    }
    
    JSObjectRef callback = JSValueToObject(ctx, args[1].jsValue(), &exception);
    if (exception || !callback) {
        return Object::createArray(ctx, 0);
    }
    
    // Get array length
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSValueRef len_val = JSObjectGetProperty(ctx, arr, lengthName, &exception);
    JSStringRelease(lengthName);
    
    if (exception) {
        return Object::createArray(ctx, 0);
    }
    
    uint32_t length = static_cast<uint32_t>(JSValueToNumber(ctx, len_val, nullptr));
    
    // Create result array
    JSObjectRef result = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    
    // Map each element
    for (uint32_t i = 0; i < length; i++) {
        JSValueRef item = JSObjectGetPropertyAtIndex(ctx, arr, i, &exception);
        if (exception) {
            exception = nullptr;
            continue;
        }
        
        // Call callback with item
        JSValueRef cb_args[1] = { item };
        JSValueRef mapped = JSObjectCallAsFunction(ctx, callback, nullptr, 1, cb_args, &exception);
        
        if (!exception && mapped) {
            JSObjectSetPropertyAtIndex(ctx, result, i, mapped, nullptr);
        }
        exception = nullptr;
    }
    
    return Value(ctx, result);
}

// Belt.Array.reduce implementation
Value belt_array_reduce(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 3) {
        return Value::undefined(ctx);
    }
    
    JSValueRef exception = nullptr;
    JSObjectRef arr = JSValueToObject(ctx, args[0].jsValue(), &exception);
    if (exception || !arr) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef callback = JSValueToObject(ctx, args[1].jsValue(), &exception);
    if (exception || !callback) {
        return Value::undefined(ctx);
    }
    
    JSValueRef initial = args[2].jsValue();
    
    // Get array length
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSValueRef len_val = JSObjectGetProperty(ctx, arr, lengthName, &exception);
    JSStringRelease(lengthName);
    
    if (exception) {
        return Value::undefined(ctx);
    }
    
    uint32_t length = static_cast<uint32_t>(JSValueToNumber(ctx, len_val, nullptr));
    
    // Reduce
    JSValueRef acc = initial;
    for (uint32_t i = 0; i < length; i++) {
        JSValueRef item = JSObjectGetPropertyAtIndex(ctx, arr, i, &exception);
        if (exception) {
            exception = nullptr;
            continue;
        }
        
        // Call callback with acc and item
        JSValueRef cb_args[2] = { acc, item };
        JSValueRef new_acc = JSObjectCallAsFunction(ctx, callback, nullptr, 2, cb_args, &exception);
        
        if (!exception && new_acc) {
            acc = new_acc;
        }
        exception = nullptr;
    }
    
    return Value(ctx, acc);
}

// Belt.Int.toString implementation
Value belt_int_to_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromString(ctx, "0");
    }
    
    int32_t n = args[0].toInt32();
    return Value::fromString(ctx, std::to_string(n));
}

// Belt.Float.toString implementation
Value belt_float_to_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromString(ctx, "0.0");
    }
    
    double n = args[0].toNumber();
    return Value::fromString(ctx, std::to_string(n));
}

} // namespace primitives
} // namespace resrt
