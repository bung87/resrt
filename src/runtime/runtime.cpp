#include "resrt/runtime.h"
#include "resrt/module_loader.h"
#include "resrt/primitives.h"
#include <iostream>
#include <sstream>

namespace resrt {

// Console implementation
static JSValueRef ConsoleLogCallback(JSContextRef ctx, JSObjectRef function,
                                      JSObjectRef thisObject, size_t argumentCount,
                                      const JSValueRef arguments[], JSValueRef* exception) {
    for (size_t i = 0; i < argumentCount; i++) {
        if (i > 0) std::cout << " ";
        
        JSStringRef str = JSValueToStringCopy(ctx, arguments[i], exception);
        if (str) {
            size_t size = JSStringGetMaximumUTF8CStringSize(str);
            std::vector<char> buffer(size);
            JSStringGetUTF8CString(str, buffer.data(), size);
            std::cout << buffer.data();
            JSStringRelease(str);
        }
    }
    std::cout << std::endl;
    
    return JSValueMakeUndefined(ctx);
}

static JSValueRef ConsoleErrorCallback(JSContextRef ctx, JSObjectRef function,
                                        JSObjectRef thisObject, size_t argumentCount,
                                        const JSValueRef arguments[], JSValueRef* exception) {
    for (size_t i = 0; i < argumentCount; i++) {
        if (i > 0) std::cerr << " ";
        
        JSStringRef str = JSValueToStringCopy(ctx, arguments[i], exception);
        if (str) {
            size_t size = JSStringGetMaximumUTF8CStringSize(str);
            std::vector<char> buffer(size);
            JSStringGetUTF8CString(str, buffer.data(), size);
            std::cerr << buffer.data();
            JSStringRelease(str);
        }
    }
    std::cerr << std::endl;
    
    return JSValueMakeUndefined(ctx);
}

// Runtime implementation
std::unique_ptr<Runtime> Runtime::create(const Config& config) {
    auto runtime = std::unique_ptr<Runtime>(new Runtime());
    if (!runtime->initialize(config)) {
        return nullptr;
    }
    return runtime;
}

Runtime::~Runtime() {
    primitives_.reset();
    module_loader_.reset();
    
    // Clear all callbacks before releasing context
    ClearAllCallbacks();
    
    if (ctx_) {
        JSGlobalContextRelease(ctx_);
    }
    if (group_) {
        JSContextGroupRelease(group_);
    }
}

bool Runtime::initialize(const Config& config) {
    // Create context group
    group_ = JSContextGroupCreate();
    if (!group_) {
        return false;
    }
    
    // Create global context
    ctx_ = JSGlobalContextCreateInGroup(group_, nullptr);
    if (!ctx_) {
        return false;
    }
    
    // Setup module loader
    module_loader_ = std::make_unique<ModuleLoader>(this);
    for (const auto& path : config.module_paths) {
        module_loader_->addPath(path);
    }
    
    // Setup console if enabled
    if (config.enable_console) {
        setupConsole();
    }
    
    // Setup global objects
    setupGlobals();
    
    // Install primitives
    installPrimitives();
    
    return true;
}

void Runtime::setupConsole() {
    JSObjectRef global = JSContextGetGlobalObject(ctx_);
    JSObjectRef console = JSObjectMake(ctx_, nullptr, nullptr);
    
    // console.log
    JSStringRef logName = JSStringCreateWithUTF8CString("log");
    JSObjectRef logFunc = JSObjectMakeFunctionWithCallback(ctx_, logName, ConsoleLogCallback);
    JSObjectSetProperty(ctx_, console, logName, logFunc, 
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(logName);
    
    // console.error
    JSStringRef errorName = JSStringCreateWithUTF8CString("error");
    JSObjectRef errorFunc = JSObjectMakeFunctionWithCallback(ctx_, errorName, ConsoleErrorCallback);
    JSObjectSetProperty(ctx_, console, errorName, errorFunc,
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(errorName);
    
    // Set console global
    JSStringRef consoleName = JSStringCreateWithUTF8CString("console");
    JSObjectSetProperty(ctx_, global, consoleName, console,
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(consoleName);
}

static JSValueRef RequireCallback(JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
                                   size_t argumentCount, const JSValueRef arguments[], 
                                   JSValueRef* exception) {
    if (argumentCount < 1) {
        return JSValueMakeUndefined(ctx);
    }
    
    JSStringRef str = JSValueToStringCopy(ctx, arguments[0], nullptr);
    size_t size = JSStringGetMaximumUTF8CStringSize(str);
    std::vector<char> buffer(size);
    JSStringGetUTF8CString(str, buffer.data(), size);
    std::string module_name(buffer.data());
    JSStringRelease(str);
    
    // Return Belt_Array for rescript/lib/js/belt_Array.js
    if (module_name.find("belt_Array") != std::string::npos) {
        JSObjectRef belt_array = JSObjectMake(ctx, nullptr, nullptr);
        
        // Export Belt_Array functions
        JSStringRef mapName = JSStringCreateWithUTF8CString("map");
        JSObjectRef mapFunc = JSObjectMakeFunctionWithCallback(ctx, mapName, 
            [](JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
               size_t argumentCount, const JSValueRef arguments[], JSValueRef* exception) -> JSValueRef {
                // Simple map implementation
                if (argumentCount < 2) return JSValueMakeUndefined(ctx);
                
                JSObjectRef arr = JSValueToObject(ctx, arguments[0], exception);
                JSObjectRef callback = JSValueToObject(ctx, arguments[1], exception);
                if (!arr || !callback) return JSValueMakeUndefined(ctx);
                
                JSStringRef lenName = JSStringCreateWithUTF8CString("length");
                JSValueRef lenVal = JSObjectGetProperty(ctx, arr, lenName, exception);
                JSStringRelease(lenName);
                uint32_t len = static_cast<uint32_t>(JSValueToNumber(ctx, lenVal, exception));
                
                JSObjectRef result = JSObjectMakeArray(ctx, 0, nullptr, exception);
                for (uint32_t i = 0; i < len; i++) {
                    JSValueRef item = JSObjectGetPropertyAtIndex(ctx, arr, i, exception);
                    JSValueRef args[1] = { item };
                    JSValueRef mapped = JSObjectCallAsFunction(ctx, callback, nullptr, 1, args, exception);
                    JSObjectSetPropertyAtIndex(ctx, result, i, mapped, exception);
                }
                return result;
            });
        JSObjectSetProperty(ctx, belt_array, mapName, mapFunc, kJSPropertyAttributeNone, nullptr);
        JSStringRelease(mapName);
        
        JSStringRef reduceName = JSStringCreateWithUTF8CString("reduce");
        JSObjectRef reduceFunc = JSObjectMakeFunctionWithCallback(ctx, reduceName,
            [](JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
               size_t argumentCount, const JSValueRef arguments[], JSValueRef* exception) -> JSValueRef {
                // Belt.Array.reduce(arr, init, callback)
                if (argumentCount < 3) return JSValueMakeUndefined(ctx);
                
                JSObjectRef arr = JSValueToObject(ctx, arguments[0], exception);
                JSValueRef initial = arguments[1];
                JSObjectRef callback = JSValueToObject(ctx, arguments[2], exception);
                if (!arr || !callback) return initial;
                
                JSStringRef lenName = JSStringCreateWithUTF8CString("length");
                JSValueRef lenVal = JSObjectGetProperty(ctx, arr, lenName, exception);
                JSStringRelease(lenName);
                uint32_t len = static_cast<uint32_t>(JSValueToNumber(ctx, lenVal, exception));
                
                JSValueRef acc = initial;
                for (uint32_t i = 0; i < len; i++) {
                    JSValueRef item = JSObjectGetPropertyAtIndex(ctx, arr, i, exception);
                    JSValueRef cb_args[2] = { acc, item };
                    acc = JSObjectCallAsFunction(ctx, callback, nullptr, 2, cb_args, exception);
                    *exception = nullptr;  // Clear any exception
                }
                return acc;
            });
        JSObjectSetProperty(ctx, belt_array, reduceName, reduceFunc, kJSPropertyAttributeNone, nullptr);
        JSStringRelease(reduceName);
        
        return belt_array;
    }
    
    // Return Belt_Int for rescript/lib/js/belt_Int.js
    if (module_name.find("belt_Int") != std::string::npos) {
        JSObjectRef belt_int = JSObjectMake(ctx, nullptr, nullptr);
        
        JSStringRef toStringName = JSStringCreateWithUTF8CString("toString");
        JSObjectRef toStringFunc = JSObjectMakeFunctionWithCallback(ctx, toStringName,
            [](JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
               size_t argumentCount, const JSValueRef arguments[], JSValueRef* exception) -> JSValueRef {
                if (argumentCount < 1) {
                    return JSValueMakeString(ctx, JSStringCreateWithUTF8CString("0"));
                }
                double n = JSValueToNumber(ctx, arguments[0], exception);
                std::string str = std::to_string(static_cast<int32_t>(n));
                return JSValueMakeString(ctx, JSStringCreateWithUTF8CString(str.c_str()));
            });
        JSObjectSetProperty(ctx, belt_int, toStringName, toStringFunc, kJSPropertyAttributeNone, nullptr);
        JSStringRelease(toStringName);
        
        return belt_int;
    }
    
    // Return Caml_int32 for handling int operations
    if (module_name.find("caml_int32") != std::string::npos || module_name.find("Caml_int32") != std::string::npos) {
        JSObjectRef caml_int32 = JSObjectMake(ctx, nullptr, nullptr);
        
        // div
        JSStringRef divName = JSStringCreateWithUTF8CString("div");
        JSObjectRef divFunc = JSObjectMakeFunctionWithCallback(ctx, divName,
            [](JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
               size_t argumentCount, const JSValueRef arguments[], JSValueRef* exception) -> JSValueRef {
                if (argumentCount < 2) return JSValueMakeNumber(ctx, 0);
                double a = JSValueToNumber(ctx, arguments[0], exception);
                double b = JSValueToNumber(ctx, arguments[1], exception);
                if (b == 0) return JSValueMakeNumber(ctx, 0);
                return JSValueMakeNumber(ctx, static_cast<int32_t>(a) / static_cast<int32_t>(b));
            });
        JSObjectSetProperty(ctx, caml_int32, divName, divFunc, kJSPropertyAttributeNone, nullptr);
        JSStringRelease(divName);
        
        // mod_
        JSStringRef modName = JSStringCreateWithUTF8CString("mod_");
        JSObjectRef modFunc = JSObjectMakeFunctionWithCallback(ctx, modName,
            [](JSContextRef ctx, JSObjectRef function, JSObjectRef thisObject,
               size_t argumentCount, const JSValueRef arguments[], JSValueRef* exception) -> JSValueRef {
                if (argumentCount < 2) return JSValueMakeNumber(ctx, 0);
                double a = JSValueToNumber(ctx, arguments[0], exception);
                double b = JSValueToNumber(ctx, arguments[1], exception);
                if (b == 0) return JSValueMakeNumber(ctx, 0);
                return JSValueMakeNumber(ctx, static_cast<int32_t>(a) % static_cast<int32_t>(b));
            });
        JSObjectSetProperty(ctx, caml_int32, modName, modFunc, kJSPropertyAttributeNone, nullptr);
        JSStringRelease(modName);
        
        return caml_int32;
    }
    
    // Return empty object for unknown modules
    return JSObjectMake(ctx, nullptr, nullptr);
}

void Runtime::setupGlobals() {
    // Setup globalThis if not present (older JSC)
    JSObjectRef global = JSContextGetGlobalObject(ctx_);
    
    JSStringRef globalThisName = JSStringCreateWithUTF8CString("globalThis");
    if (!JSObjectHasProperty(ctx_, global, globalThisName)) {
        JSObjectSetProperty(ctx_, global, globalThisName, global,
                            kJSPropertyAttributeNone, nullptr);
    }
    JSStringRelease(globalThisName);
    
    // Setup CommonJS exports object (for simple scripts)
    JSObjectRef exports = JSObjectMake(ctx_, nullptr, nullptr);
    JSStringRef exportsName = JSStringCreateWithUTF8CString("exports");
    JSObjectSetProperty(ctx_, global, exportsName, exports,
                        kJSPropertyAttributeNone, nullptr);
    
    // Also set module.exports
    JSObjectRef module_obj = JSObjectMake(ctx_, nullptr, nullptr);
    JSStringRef moduleName = JSStringCreateWithUTF8CString("module");
    JSObjectSetProperty(ctx_, module_obj, exportsName, exports,
                        kJSPropertyAttributeNone, nullptr);
    JSObjectSetProperty(ctx_, global, moduleName, module_obj,
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(exportsName);
    JSStringRelease(moduleName);
    
    // Setup require function
    JSObjectRef require = JSObjectMakeFunctionWithCallback(ctx_, nullptr, RequireCallback);
    JSStringRef requireName = JSStringCreateWithUTF8CString("require");
    JSObjectSetProperty(ctx_, global, requireName, require,
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(requireName);
}

void Runtime::installPrimitives() {
    primitives_ = std::make_unique<PrimitiveRegistry>(this);
    primitives_->installAll();
}

Value Runtime::execute(const std::string& js_code, const std::string& source_url) {
    JSStringRef script = JSStringCreateWithUTF8CString(js_code.c_str());
    JSStringRef sourceURL = JSStringCreateWithUTF8CString(source_url.c_str());
    
    JSValueRef exception = nullptr;
    JSValueRef result = JSEvaluateScript(ctx_, script, nullptr, sourceURL, 1, &exception);
    
    JSStringRelease(script);
    JSStringRelease(sourceURL);
    
    if (exception) {
        throw JSError(ctx_, exception);
    }
    
    return Value(ctx_, result);
}

Value Runtime::loadModule(const std::filesystem::path& path) {
    return module_loader_->load(path);
}

Object Runtime::global() const {
    return Object(ctx_, JSContextGetGlobalObject(ctx_));
}

void Runtime::registerNativeModule(const std::string& name, NativeModuleFactory factory) {
    native_modules_[name] = factory;
}

void Runtime::collectGarbage() {
    JSGarbageCollect(ctx_);
}

// JSError implementation
JSError::JSError(JSContextRef ctx, JSValueRef exception)
    : std::runtime_error("") {
    
    // Get message
    JSStringRef msgStr = JSValueToStringCopy(ctx, exception, nullptr);
    if (msgStr) {
        size_t size = JSStringGetMaximumUTF8CStringSize(msgStr);
        std::vector<char> buffer(size);
        JSStringGetUTF8CString(msgStr, buffer.data(), size);
        message_ = buffer.data();
        JSStringRelease(msgStr);
    }
    
    // Try to get stack trace
    if (JSValueIsObject(ctx, exception)) {
        JSObjectRef obj = JSValueToObject(ctx, exception, nullptr);
        if (obj) {
            JSStringRef stackName = JSStringCreateWithUTF8CString("stack");
            if (JSObjectHasProperty(ctx, obj, stackName)) {
                JSValueRef stackVal = JSObjectGetProperty(ctx, obj, stackName, nullptr);
                JSStringRef stackStr = JSValueToStringCopy(ctx, stackVal, nullptr);
                if (stackStr) {
                    size_t size = JSStringGetMaximumUTF8CStringSize(stackStr);
                    std::vector<char> buffer(size);
                    JSStringGetUTF8CString(stackStr, buffer.data(), size);
                    stack_ = buffer.data();
                    JSStringRelease(stackStr);
                }
            }
            JSStringRelease(stackName);
        }
    }
    
    // Set std::runtime_error message
    static_cast<std::runtime_error&>(*this) = std::runtime_error(message_);
}

} // namespace resrt
