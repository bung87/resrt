#include "resrt/runtime.h"
#include <cassert>
#include <unordered_map>

namespace resrt {

// Value implementation
Value::Value(JSContextRef ctx, JSValueRef value) 
    : ctx_(ctx), value_(value) {
    if (ctx_ && value_) {
        JSValueProtect(ctx_, value_);
    }
}

Value::~Value() {
    release();
}

Value::Value(const Value& other) 
    : ctx_(other.ctx_), value_(other.value_) {
    if (ctx_ && value_) {
        retain();
    }
}

Value& Value::operator=(const Value& other) {
    if (this != &other) {
        release();
        ctx_ = other.ctx_;
        value_ = other.value_;
        if (ctx_ && value_) {
            retain();
        }
    }
    return *this;
}

Value::Value(Value&& other) noexcept
    : ctx_(other.ctx_), value_(other.value_) {
    other.ctx_ = nullptr;
    other.value_ = nullptr;
}

Value& Value::operator=(Value&& other) noexcept {
    if (this != &other) {
        release();
        ctx_ = other.ctx_;
        value_ = other.value_;
        other.ctx_ = nullptr;
        other.value_ = nullptr;
    }
    return *this;
}

void Value::retain() {
    if (ctx_ && value_) {
        JSValueProtect(ctx_, value_);
    }
}

void Value::release() {
    if (ctx_ && value_) {
        JSValueUnprotect(ctx_, value_);
    }
}

bool Value::isUndefined() const {
    return JSValueGetType(ctx_, value_) == kJSTypeUndefined;
}

bool Value::isNull() const {
    return JSValueGetType(ctx_, value_) == kJSTypeNull;
}

bool Value::isNullOrUndefined() const {
    return isNull() || isUndefined();
}

bool Value::isBoolean() const {
    return JSValueGetType(ctx_, value_) == kJSTypeBoolean;
}

bool Value::isNumber() const {
    return JSValueGetType(ctx_, value_) == kJSTypeNumber;
}

bool Value::isString() const {
    return JSValueGetType(ctx_, value_) == kJSTypeString;
}

bool Value::isObject() const {
    return JSValueIsObject(ctx_, value_);
}

bool Value::isArray() const {
    return JSValueIsArray(ctx_, value_);
}

bool Value::isFunction() const {
    if (!isObject()) return false;
    return JSObjectIsFunction(ctx_, (JSObjectRef)value_);
}

bool Value::toBool() const {
    return JSValueToBoolean(ctx_, value_);
}

double Value::toNumber() const {
    JSValueRef exception = nullptr;
    double result = JSValueToNumber(ctx_, value_, &exception);
    if (exception) {
        throw JSError(ctx_, exception);
    }
    return result;
}

int32_t Value::toInt32() const {
    return static_cast<int32_t>(toNumber());
}

std::string Value::toString() const {
    JSValueRef exception = nullptr;
    JSStringRef str = JSValueToStringCopy(ctx_, value_, &exception);
    if (exception) {
        throw JSError(ctx_, exception);
    }
    
    size_t size = JSStringGetMaximumUTF8CStringSize(str);
    std::vector<char> buffer(size);
    JSStringGetUTF8CString(str, buffer.data(), size);
    JSStringRelease(str);
    
    return std::string(buffer.data());
}

Object Value::toObject() const {
    JSValueRef exception = nullptr;
    JSObjectRef obj = JSValueToObject(ctx_, value_, &exception);
    if (exception) {
        throw JSError(ctx_, exception);
    }
    return Object(ctx_, obj);
}

Function Value::toFunction() const {
    return Function(ctx_, (JSObjectRef)value_);
}

Value Value::undefined(JSContextRef ctx) {
    return Value(ctx, JSValueMakeUndefined(ctx));
}

Value Value::null(JSContextRef ctx) {
    return Value(ctx, JSValueMakeNull(ctx));
}

Value Value::fromBool(JSContextRef ctx, bool value) {
    return Value(ctx, JSValueMakeBoolean(ctx, value));
}

Value Value::fromNumber(JSContextRef ctx, double value) {
    return Value(ctx, JSValueMakeNumber(ctx, value));
}

Value Value::fromInt32(JSContextRef ctx, int32_t value) {
    return fromNumber(ctx, static_cast<double>(value));
}

Value Value::fromString(JSContextRef ctx, const std::string& value) {
    JSStringRef str = JSStringCreateWithUTF8CString(value.c_str());
    JSValueRef result = JSValueMakeString(ctx, str);
    JSStringRelease(str);
    return Value(ctx, result);
}

// Object implementation
Object::Object(JSContextRef ctx, JSObjectRef obj) 
    : Value(ctx, (JSValueRef)obj) {
}

Value Object::get(const std::string& property) const {
    JSStringRef prop = JSStringCreateWithUTF8CString(property.c_str());
    JSValueRef exception = nullptr;
    JSValueRef result = JSObjectGetProperty(ctx_, jsObject(), prop, &exception);
    JSStringRelease(prop);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
    return Value(ctx_, result);
}

void Object::set(const std::string& property, const Value& value) const {
    JSStringRef prop = JSStringCreateWithUTF8CString(property.c_str());
    JSValueRef exception = nullptr;
    JSObjectSetProperty(ctx_, jsObject(), prop, value.jsValue(),
                        kJSPropertyAttributeNone, &exception);
    JSStringRelease(prop);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
}

void Object::set(const std::string& property, const std::string& value) const {
    set(property, Value::fromString(ctx_, value));
}

void Object::set(const std::string& property, double value) const {
    set(property, Value::fromNumber(ctx_, value));
}

void Object::set(const std::string& property, int32_t value) const {
    set(property, Value::fromInt32(ctx_, value));
}

void Object::set(const std::string& property, bool value) const {
    set(property, Value::fromBool(ctx_, value));
}

bool Object::has(const std::string& property) const {
    JSStringRef prop = JSStringCreateWithUTF8CString(property.c_str());
    bool result = JSObjectHasProperty(ctx_, jsObject(), prop);
    JSStringRelease(prop);
    return result;
}

bool Object::remove(const std::string& property) const {
    JSStringRef prop = JSStringCreateWithUTF8CString(property.c_str());
    JSValueRef exception = nullptr;
    bool result = JSObjectDeleteProperty(ctx_, jsObject(), prop, &exception);
    JSStringRelease(prop);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
    return result;
}

Value Object::getAtIndex(uint32_t index) const {
    JSValueRef exception = nullptr;
    JSValueRef result = JSObjectGetPropertyAtIndex(ctx_, jsObject(), index, &exception);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
    return Value(ctx_, result);
}

void Object::setAtIndex(uint32_t index, const Value& value) const {
    JSValueRef exception = nullptr;
    JSObjectSetPropertyAtIndex(ctx_, jsObject(), index, value.jsValue(), &exception);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
}

uint32_t Object::arrayLength() const {
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSValueRef lengthVal = JSObjectGetProperty(ctx_, jsObject(), lengthName, nullptr);
    JSStringRelease(lengthName);
    return static_cast<uint32_t>(JSValueToNumber(ctx_, lengthVal, nullptr));
}

Function Object::asFunction() const {
    return Function(ctx_, jsObject());
}

Object Object::create(JSContextRef ctx) {
    return Object(ctx, JSObjectMake(ctx, nullptr, nullptr));
}

Object Object::createArray(JSContextRef ctx, uint32_t length) {
    JSObjectRef arr = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    if (length > 0) {
        JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
        JSObjectSetProperty(ctx, arr, lengthName, JSValueMakeNumber(ctx, length),
                           kJSPropertyAttributeNone, nullptr);
        JSStringRelease(lengthName);
    }
    return Object(ctx, arr);
}

// Function implementation
Function::Function(JSContextRef ctx, JSObjectRef func)
    : Object(ctx, func) {
}

Value Function::call() const {
    return callWithThis(Value::undefined(ctx_), {});
}

Value Function::call(const Value& arg1) const {
    std::vector<Value> args = { arg1 };
    return callWithThis(Value::undefined(ctx_), args);
}

Value Function::call(const Value& arg1, const Value& arg2) const {
    std::vector<Value> args = { arg1, arg2 };
    return callWithThis(Value::undefined(ctx_), args);
}

Value Function::call(const std::vector<Value>& args) const {
    return callWithThis(Value::undefined(ctx_), args);
}

Value Function::callWithThis(const Value& this_obj, const std::vector<Value>& args) const {
    std::vector<JSValueRef> raw_args;
    raw_args.reserve(args.size());
    for (const auto& arg : args) {
        raw_args.push_back(arg.jsValue());
    }
    
    JSValueRef exception = nullptr;
    JSValueRef result = JSObjectCallAsFunction(ctx_, jsObject(),
                                                (JSObjectRef)this_obj.jsValue(),
                                                raw_args.size(),
                                                raw_args.data(),
                                                &exception);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
    return Value(ctx_, result);
}

// Static storage for callbacks - map from function object address to callback
static std::unordered_map<void*, std::function<Value(JSContextRef, JSObjectRef, const std::vector<Value>&)>> g_callbackMap;

// Clear all callbacks (call before destroying runtime)
void ClearAllCallbacks() {
    g_callbackMap.clear();
}

static JSValueRef StaticFunctionCallback(JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
                                          size_t argumentCount, const JSValueRef arguments[], 
                                          JSValueRef* exception) {
    // Look up callback by function address
    auto it = g_callbackMap.find(function);
    if (it == g_callbackMap.end()) {
        return JSValueMakeUndefined(ctx);
    }
    
    auto& callback = it->second;
    
    try {
        std::vector<Value> args;
        args.reserve(argumentCount);
        for (size_t i = 0; i < argumentCount; i++) {
            args.emplace_back(ctx, arguments[i]);
        }
        
        Value result = callback(ctx, thisObject, args);
        return result.releaseJsValue();
    } catch (const std::exception& e) {
        // Create JS error
        JSStringRef msg = JSStringCreateWithUTF8CString(e.what());
        *exception = JSValueMakeString(ctx, msg);
        JSStringRelease(msg);
        return JSValueMakeUndefined(ctx);
    }
}

Function Function::create(JSContextRef ctx, const std::string& name, Callback callback) {
    // Create function first to get its address
    JSObjectRef func = JSObjectMakeFunctionWithCallback(ctx, nullptr, StaticFunctionCallback);
    
    // Store callback in map using function address as key
    g_callbackMap[func] = callback;
    
    // Set function name
    if (!name.empty()) {
        JSStringRef nameStr = JSStringCreateWithUTF8CString(name.c_str());
        JSStringRef nameProp = JSStringCreateWithUTF8CString("name");
        JSObjectSetProperty(ctx, func, nameProp,
                            JSValueMakeString(ctx, nameStr),
                            kJSPropertyAttributeReadOnly | kJSPropertyAttributeDontEnum,
                            nullptr);
        JSStringRelease(nameStr);
        JSStringRelease(nameProp);
    }
    
    return Function(ctx, func);
}

} // namespace resrt
