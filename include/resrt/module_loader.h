#pragma once

#include "runtime.h"
#include <optional>

namespace resrt {

/**
 * Module resolution result
 */
struct ResolvedModule {
    std::filesystem::path path;
    std::string type;  // "es6", "commonjs", "json", "native"
};

/**
 * Module loader interface
 */
class ModuleLoader {
public:
    explicit ModuleLoader(Runtime* runtime);
    ~ModuleLoader();

    /**
     * Add a module search path
     */
    void addPath(const std::filesystem::path& path);

    /**
     * Resolve a module specifier
     * 
     * @param specifier Module specifier (e.g., "./foo", "lodash")
     * @param referrer Path of the importing module
     * @return Resolved module info or nullopt if not found
     */
    std::optional<ResolvedModule> resolve(
        const std::string& specifier,
        const std::filesystem::path& referrer
    ) const;

    /**
     * Load a module
     * 
     * @param path Resolved module path
     * @return Module exports as JS value
     */
    Value load(const std::filesystem::path& path);

    /**
     * Load ES6 module
     */
    Value loadES6(const std::filesystem::path& path);

    /**
     * Load CommonJS module
     */
    Value loadCommonJS(const std::filesystem::path& path);

    /**
     * Load JSON module
     */
    Value loadJSON(const std::filesystem::path& path);

    /**
     * Check if module is cached
     */
    bool isCached(const std::filesystem::path& path) const;

    /**
     * Clear module cache
     */
    void clearCache();

private:
    Runtime* runtime_;
    std::vector<std::filesystem::path> paths_;
    std::unordered_map<std::string, Value> cache_;

    // Read file contents
    std::string readFile(const std::filesystem::path& path) const;
    
    // Parse package.json
    std::optional<std::filesystem::path> parsePackageJson(
        const std::filesystem::path& package_dir
    ) const;
};

} // namespace resrt
