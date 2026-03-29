#pragma once

#include <JavaScriptCore/JavaScript.h>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <unordered_map>
#include <vector>
#include <filesystem>

namespace resrt {

// Forward declarations
class Value;
class Object;
class Function;
class Context;
class ModuleLoader;
class PrimitiveRegistry;

/**
 * Runtime configuration
 */
struct Config {
    // Enable console API (console.log, etc.)
    bool enable_console = true;
    
    // Module search paths
    std::vector<std::filesystem::path> module_paths;
    
    // Enable ES6 module support
    bool es6_modules = true;
    
    // Enable CommonJS module support
    bool commonjs_modules = true;
    
    // Maximum stack size in bytes (0 for default)
    size_t max_stack_size = 0;
    
    // Enable inspector/debugger support
    bool enable_inspector = false;
};

/**
 * Native module factory function
 */
using NativeModuleFactory = std::function<void(JSContextRef ctx, JSObjectRef exports)>;

/**
 * ReScript Runtime
 * 
 * Main entry point for executing ReScript-compiled JavaScript
 * using the JavaScriptCore engine.
 */
class Runtime {
public:
    /**
     * Create a new runtime instance
     */
    static std::unique_ptr<Runtime> create(const Config& config = {});
    
    /**
     * Destroy the runtime
     */
    ~Runtime();

    // Disable copy/move
    Runtime(const Runtime&) = delete;
    Runtime& operator=(const Runtime&) = delete;
    Runtime(Runtime&&) = delete;
    Runtime& operator=(Runtime&&) = delete;

    /**
     * Execute JavaScript code
     * 
     * @param js_code The JavaScript code to execute
     * @param source_url Source URL for error reporting
     * @return The result value
     * @throws std::runtime_error on execution error
     */
    Value execute(const std::string& js_code, 
                  const std::string& source_url = "<main>");

    /**
     * Load and execute a module from file
     * 
     * @param path Path to the module file
     * @return The module exports
     * @throws std::runtime_error on load/execution error
     */
    Value loadModule(const std::filesystem::path& path);

    /**
     * Get the global object
     */
    Object global() const;

    /**
     * Register a native module
     * 
     * @param name Module name (e.g., "fs", "path")
     * @param factory Factory function to create the module
     */
    void registerNativeModule(const std::string& name, NativeModuleFactory factory);

    /**
     * Get the underlying JSC context
     */
    JSContextRef context() const { return ctx_; }

    /**
     * Get the module loader
     */
    ModuleLoader* module_loader() const { return module_loader_.get(); }

    /**
     * Collect garbage
     */
    void collectGarbage();

    // Clear all registered function callbacks (internal use)
    friend void ClearAllCallbacks();
    
private:
    Runtime() = default;
    
    bool initialize(const Config& config);
    void setupConsole();
    void setupGlobals();
    void installPrimitives();

    JSGlobalContextRef ctx_ = nullptr;
    JSContextGroupRef group_ = nullptr;
    std::unique_ptr<ModuleLoader> module_loader_;
    std::unique_ptr<PrimitiveRegistry> primitives_;
    std::unordered_map<std::string, NativeModuleFactory> native_modules_;
};

/**
 * JavaScript value wrapper
 */
class Value {
public:
    Value() = default;
    Value(JSContextRef ctx, JSValueRef value);
    ~Value();

    // Copy/move semantics with proper GC protection
    Value(const Value& other);
    Value& operator=(const Value& other);
    Value(Value&& other) noexcept;
    Value& operator=(Value&& other) noexcept;

    // Type checking
    bool isUndefined() const;
    bool isNull() const;
    bool isNullOrUndefined() const;
    bool isBoolean() const;
    bool isNumber() const;
    bool isString() const;
    bool isObject() const;
    bool isArray() const;
    bool isFunction() const;

    // Type conversion (may throw)
    bool toBool() const;
    double toNumber() const;
    int32_t toInt32() const;
    std::string toString() const;
    Object toObject() const;
    Function toFunction() const;

    // Access raw value
    JSValueRef jsValue() const { return value_; }
    JSContextRef context() const { return ctx_; }
    
    // Release ownership of the JSValue (caller is now responsible)
    JSValueRef releaseJsValue() {
        JSValueRef v = value_;
        value_ = nullptr;
        ctx_ = nullptr;
        return v;
    }

    // Create values
    static Value undefined(JSContextRef ctx);
    static Value null(JSContextRef ctx);
    static Value fromBool(JSContextRef ctx, bool value);
    static Value fromNumber(JSContextRef ctx, double value);
    static Value fromInt32(JSContextRef ctx, int32_t value);
    static Value fromString(JSContextRef ctx, const std::string& value);

protected:
    JSContextRef ctx_ = nullptr;
    JSValueRef value_ = nullptr;

private:
    void retain();
    void release();
};

// Internal: Clear all registered function callbacks
void ClearAllCallbacks();

/**
 * JavaScript object wrapper
 */
class Object : public Value {
public:
    Object() = default;
    Object(JSContextRef ctx, JSObjectRef obj);

    // Property access
    Value get(const std::string& property) const;
    void set(const std::string& property, const Value& value) const;
    void set(const std::string& property, const std::string& value) const;
    void set(const std::string& property, double value) const;
    void set(const std::string& property, int32_t value) const;
    void set(const std::string& property, bool value) const;
    bool has(const std::string& property) const;
    bool remove(const std::string& property) const;

    // Array-like access (for arrays)
    Value getAtIndex(uint32_t index) const;
    void setAtIndex(uint32_t index, const Value& value) const;

    // Get array length (for arrays)
    uint32_t arrayLength() const;

    // Get object as function
    Function asFunction() const;

    // Access raw object
    JSObjectRef jsObject() const { return (JSObjectRef)jsValue(); }

    // Create new object
    static Object create(JSContextRef ctx);
    static Object createArray(JSContextRef ctx, uint32_t length = 0);
};

/**
 * JavaScript function wrapper
 */
class Function : public Object {
public:
    Function() = default;
    Function(JSContextRef ctx, JSObjectRef func);

    // Call function
    Value call() const;
    Value call(const Value& arg1) const;
    Value call(const Value& arg1, const Value& arg2) const;
    Value call(const std::vector<Value>& args) const;
    Value callWithThis(const Value& this_obj, const std::vector<Value>& args) const;

    // Create function from C++ callback
    using Callback = std::function<Value(JSContextRef, JSObjectRef this_obj, 
                                          const std::vector<Value>& args)>;
    static Function create(JSContextRef ctx, const std::string& name, Callback callback);
};

/**
 * Exception thrown on JavaScript errors
 */
class JSError : public std::runtime_error {
public:
    JSError(JSContextRef ctx, JSValueRef exception);

    const std::string& message() const { return message_; }
    const std::string& stack() const { return stack_; }
    const std::optional<std::string>& file() const { return file_; }
    std::optional<int> line() const { return line_; }
    std::optional<int> column() const { return column_; }

private:
    std::string message_;
    std::string stack_;
    std::optional<std::string> file_;
    std::optional<int> line_;
    std::optional<int> column_;
};

} // namespace resrt
