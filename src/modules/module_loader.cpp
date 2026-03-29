#include "resrt/module_loader.h"
#include <fstream>

namespace resrt {

ModuleLoader::ModuleLoader(Runtime* runtime) : runtime_(runtime) {
}

ModuleLoader::~ModuleLoader() = default;

void ModuleLoader::addPath(const std::filesystem::path& path) {
    paths_.push_back(path);
}

std::optional<ResolvedModule> ModuleLoader::resolve(
    const std::string& specifier,
    const std::filesystem::path& referrer
) const {
    // Simple resolution - just check if file exists
    std::filesystem::path target;
    
    if (specifier.starts_with("./") || specifier.starts_with("../")) {
        // Relative path
        target = referrer.parent_path() / specifier;
    } else {
        // Check in module paths
        for (const auto& path : paths_) {
            target = path / specifier;
            if (std::filesystem::exists(target)) {
                break;
            }
        }
    }
    
    // Try extensions
    if (!std::filesystem::exists(target)) {
        for (const auto& ext : {".mjs", ".js", ".cjs"}) {
            if (std::filesystem::exists(target.string() + ext)) {
                target = target.string() + ext;
                break;
            }
        }
    }
    
    if (std::filesystem::exists(target)) {
        std::string type = "commonjs";
        if (target.extension() == ".mjs") {
            type = "es6";
        } else if (target.extension() == ".json") {
            type = "json";
        }
        return ResolvedModule{target, type};
    }
    
    return std::nullopt;
}

Value ModuleLoader::load(const std::filesystem::path& path) {
    // Check cache
    std::string path_str = path.string();
    auto it = cache_.find(path_str);
    if (it != cache_.end()) {
        return it->second;
    }
    
    // Determine type from extension
    std::string type = "commonjs";
    if (path.extension() == ".mjs") {
        type = "es6";
    } else if (path.extension() == ".json") {
        type = "json";
    }
    
    if (type == "es6") {
        return loadES6(path);
    } else if (type == "json") {
        return loadJSON(path);
    } else {
        return loadCommonJS(path);
    }
}

Value ModuleLoader::loadES6(const std::filesystem::path& path) {
    std::string code = readFile(path);
    
    // For now, treat ES6 as regular script
    // Full ES6 module support requires more infrastructure
    JSValueRef exception = nullptr;
    JSStringRef script = JSStringCreateWithUTF8CString(code.c_str());
    JSStringRef sourceURL = JSStringCreateWithUTF8CString(path.string().c_str());
    
    JSValueRef result = JSEvaluateScript(runtime_->context(), script, nullptr, sourceURL, 1, &exception);
    
    JSStringRelease(script);
    JSStringRelease(sourceURL);
    
    if (exception) {
        throw JSError(runtime_->context(), exception);
    }
    
    Value val(runtime_->context(), result);
    cache_[path.string()] = val;
    return val;
}

Value ModuleLoader::loadCommonJS(const std::filesystem::path& path) {
    std::string code = readFile(path);
    
    // Wrap in CommonJS module pattern
    std::string wrapped = R"(
(function(exports, require, module, __filename, __dirname) {
)" + code + R"(
});
)";
    
    JSContextRef ctx = runtime_->context();
    
    // Create module and exports objects
    JSObjectRef module_obj = JSObjectMake(ctx, nullptr, nullptr);
    JSObjectRef exports_obj = JSObjectMake(ctx, nullptr, nullptr);
    
    JSStringRef exports_name = JSStringCreateWithUTF8CString("exports");
    JSObjectSetProperty(ctx, module_obj, exports_name, exports_obj, kJSPropertyAttributeNone, nullptr);
    JSStringRelease(exports_name);
    
    // Compile wrapper
    JSStringRef script = JSStringCreateWithUTF8CString(wrapped.c_str());
    JSObjectRef wrapper_fn = JSObjectMakeFunction(ctx, nullptr, 0, nullptr, script, nullptr, 1, nullptr);
    JSStringRelease(script);
    
    // Call wrapper with module setup
    JSValueRef args[5] = {
        exports_obj,
        JSValueMakeNull(ctx),  // require - TODO
        module_obj,
        JSValueMakeString(ctx, JSStringCreateWithUTF8CString(path.string().c_str())),
        JSValueMakeString(ctx, JSStringCreateWithUTF8CString(path.parent_path().string().c_str()))
    };
    
    JSValueRef exception = nullptr;
    JSObjectCallAsFunction(ctx, wrapper_fn, nullptr, 5, args, &exception);
    
    if (exception) {
        throw JSError(ctx, exception);
    }
    
    // Return module.exports
    JSValueRef result = JSObjectGetProperty(ctx, module_obj, exports_name, nullptr);
    Value val(ctx, result);
    cache_[path.string()] = val;
    return val;
}

Value ModuleLoader::loadJSON(const std::filesystem::path& path) {
    std::string content = readFile(path);
    
    JSStringRef json = JSStringCreateWithUTF8CString(content.c_str());
    JSValueRef result = JSValueMakeFromJSONString(runtime_->context(), json);
    JSStringRelease(json);
    
    Value val(runtime_->context(), result);
    cache_[path.string()] = val;
    return val;
}

bool ModuleLoader::isCached(const std::filesystem::path& path) const {
    return cache_.find(path.string()) != cache_.end();
}

void ModuleLoader::clearCache() {
    cache_.clear();
}

std::string ModuleLoader::readFile(const std::filesystem::path& path) const {
    std::ifstream file(path);
    if (!file) {
        throw std::runtime_error("Cannot open file: " + path.string());
    }
    
    return std::string((std::istreambuf_iterator<char>(file)),
                       std::istreambuf_iterator<char>());
}

} // namespace resrt
