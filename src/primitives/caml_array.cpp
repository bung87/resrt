#include "resrt/primitives.h"

namespace resrt {
namespace primitives {

// Extract subarray
Value caml_array_sub(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 3) {
        return Object::createArray(ctx, 0);
    }
    
    JSObjectRef src = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    int32_t offset = args[1].toInt32();
    int32_t length = args[2].toInt32();
    
    JSObjectRef dst = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    
    for (int32_t i = 0; i < length; i++) {
        JSValueRef item = JSObjectGetPropertyAtIndex(ctx, src, offset + i, nullptr);
        JSObjectSetPropertyAtIndex(ctx, dst, i, item, nullptr);
    }
    
    // Set length property
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSObjectSetProperty(ctx, dst, lengthName, JSValueMakeNumber(ctx, length),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(lengthName);
    
    return Value(ctx, dst);
}

// Concatenate multiple arrays
Value caml_array_concat(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Object::createArray(ctx, 0);
    }
    
    // Get the outer array
    JSValueRef exception = nullptr;
    JSObjectRef arrays = JSValueToObject(ctx, args[0].jsValue(), &exception);
    if (exception || !arrays) {
        return Object::createArray(ctx, 0);
    }
    
    // Get number of arrays
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSValueRef len_val = JSObjectGetProperty(ctx, arrays, lengthName, &exception);
    if (exception) {
        JSStringRelease(lengthName);
        return Object::createArray(ctx, 0);
    }
    uint32_t num_arrays = static_cast<uint32_t>(JSValueToNumber(ctx, len_val, nullptr));
    
    // Create empty result array
    JSObjectRef result = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    uint32_t result_index = 0;
    
    // Copy elements from each array
    for (uint32_t i = 0; i < num_arrays; i++) {
        JSValueRef arr = JSObjectGetPropertyAtIndex(ctx, arrays, i, &exception);
        if (exception || !arr || !JSValueIsObject(ctx, arr)) {
            exception = nullptr;
            continue;
        }
        
        JSObjectRef src_arr = JSValueToObject(ctx, arr, nullptr);
        
        // Get source array length
        JSValueRef src_len_val = JSObjectGetProperty(ctx, src_arr, lengthName, &exception);
        if (exception) {
            exception = nullptr;
            continue;
        }
        uint32_t src_len = static_cast<uint32_t>(JSValueToNumber(ctx, src_len_val, nullptr));
        
        // Copy elements
        for (uint32_t j = 0; j < src_len; j++) {
            JSValueRef item = JSObjectGetPropertyAtIndex(ctx, src_arr, j, &exception);
            if (!exception && item) {
                JSObjectSetPropertyAtIndex(ctx, result, result_index++, item, nullptr);
            }
            exception = nullptr;
        }
    }
    
    JSStringRelease(lengthName);
    return Value(ctx, result);
}

// Create array with initial value
Value caml_make_vect(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Object::createArray(ctx, 0);
    }
    
    int32_t length = args[0].toInt32();
    JSValueRef init = args[1].jsValue();
    
    JSObjectRef arr = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    
    for (int32_t i = 0; i < length; i++) {
        JSObjectSetPropertyAtIndex(ctx, arr, i, init, nullptr);
    }
    
    // Set length
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSObjectSetProperty(ctx, arr, lengthName, JSValueMakeNumber(ctx, length),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(lengthName);
    
    return Value(ctx, arr);
}

// Array blit (copy)
Value caml_array_blit(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 5) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef src = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    int32_t src_offset = args[1].toInt32();
    JSObjectRef dst = JSValueToObject(ctx, args[2].jsValue(), nullptr);
    int32_t dst_offset = args[3].toInt32();
    int32_t length = args[4].toInt32();
    
    // Copy elements
    for (int32_t i = 0; i < length; i++) {
        JSValueRef item = JSObjectGetPropertyAtIndex(ctx, src, src_offset + i, nullptr);
        JSObjectSetPropertyAtIndex(ctx, dst, dst_offset + i, item, nullptr);
    }
    
    return Value::undefined(ctx);
}

// Fill array range
Value caml_array_fill(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 4) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef arr = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    int32_t offset = args[1].toInt32();
    int32_t length = args[2].toInt32();
    JSValueRef value = args[3].jsValue();
    
    for (int32_t i = 0; i < length; i++) {
        JSObjectSetPropertyAtIndex(ctx, arr, offset + i, value, nullptr);
    }
    
    return Value::undefined(ctx);
}

} // namespace primitives
} // namespace resrt
