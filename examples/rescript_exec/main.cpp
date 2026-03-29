#include <resrt/runtime.h>
#include <iostream>
#include <fstream>
#include <sstream>
#include <cstdlib>
#include <filesystem>

namespace fs = std::filesystem;

void printUsage(const char* program) {
    std::cout << "Usage: " << program << " <file>" << std::endl;
    std::cout << "       " << program << " <file.res>    # Compile and run ReScript" << std::endl;
    std::cout << "       " << program << " <file.bs.js>  # Run compiled JS" << std::endl;
    std::cout << "       " << program << " -e <code>     # Execute inline code" << std::endl;
    std::cout << std::endl;
    std::cout << "Environment variables:" << std::endl;
    std::cout << "  RESCRIPT_CMD    Path to rescript compiler (default: npx rescript)" << std::endl;
}

// Check if rescript is available
bool hasRescript() {
    const char* rescript = std::getenv("RESCRIPT_CMD");
    if (rescript) return true;
    
    // Check if npx is available
    int result = std::system("which npx > /dev/null 2>&1");
    return result == 0;
}

// Find ReScript project root (directory containing rescript.json)
fs::path findProjectRoot(const fs::path& startDir) {
    fs::path current = startDir;
    
    // Search up to 5 parent directories
    for (int i = 0; i < 5; i++) {
        if (fs::exists(current / "rescript.json")) {
            return current;
        }
        if (fs::exists(current / "bsconfig.json")) {
            return current;
        }
        if (!current.has_parent_path()) {
            break;
        }
        current = current.parent_path();
    }
    
    // Default to start directory if no project root found
    return startDir;
}

// Compile rescript project
bool compileRescriptProject(const fs::path& projectRoot) {
    const char* rescript = std::getenv("RESCRIPT_CMD");
    std::string cmd = "cd " + projectRoot.string() + " && ";
    
    if (rescript) {
        cmd += std::string(rescript) + " build";
    } else {
        cmd += "npx rescript build";
    }
    
    std::cout << "[resrt] Compiling ReScript project in " << projectRoot << "..." << std::endl;
    int result = std::system(cmd.c_str());
    return result == 0;
}

// Get the compiled JS path from .res path
fs::path getCompiledPath(const fs::path& resFile) {
    // Replace .res with .bs.js
    std::string stem = resFile.stem().string();
    return resFile.parent_path() / (stem + ".bs.js");
}

// Check if compiled file is up to date
bool isCompiledUpToDate(const fs::path& resFile) {
    fs::path compiled = getCompiledPath(resFile);
    
    if (!fs::exists(compiled)) {
        return false;
    }
    
    auto resTime = fs::last_write_time(resFile);
    auto compiledTime = fs::last_write_time(compiled);
    
    return compiledTime >= resTime;
}

int main(int argc, char* argv[]) {
    if (argc < 2) {
        printUsage(argv[0]);
        return 1;
    }
    
    try {
        auto runtime = resrt::Runtime::create({
            .enable_console = true,
            .module_paths = {"."}
        });
        
        if (!runtime) {
            std::cerr << "Failed to create runtime" << std::endl;
            return 1;
        }
        
        std::string arg1 = argv[1];
        
        if (arg1 == "-e" && argc >= 3) {
            // Execute inline code
            std::string code = argv[2];
            auto result = runtime->execute(code, "<inline>");
            
            if (!result.isUndefined() && !result.isNull()) {
                std::cout << result.toString() << std::endl;
            }
        } else {
            // File execution
            fs::path inputPath = arg1;
            
            if (!fs::exists(inputPath)) {
                std::cerr << "File not found: " << arg1 << std::endl;
                return 1;
            }
            
            fs::path jsPath;
            
            // Check file extension
            if (inputPath.extension() == ".res") {
                // ReScript file - need to compile
                if (!hasRescript()) {
                    std::cerr << "ReScript compiler not found. Please install it:" << std::endl;
                    std::cerr << "  npm install -g rescript" << std::endl;
                    std::cerr << "Or set RESCRIPT_CMD to the compiler path" << std::endl;
                    return 1;
                }
                
                // Find project root
                fs::path projectRoot = findProjectRoot(inputPath.parent_path());
                
                // Check if we need to compile
                if (!isCompiledUpToDate(inputPath)) {
                    // Compile the project
                    if (!compileRescriptProject(projectRoot)) {
                        std::cerr << "Failed to compile " << arg1 << std::endl;
                        return 1;
                    }
                } else {
                    std::cout << "[resrt] Using cached " << getCompiledPath(inputPath).filename() << std::endl;
                }
                
                jsPath = getCompiledPath(inputPath);
            } else if (inputPath.extension() == ".js" || inputPath.extension() == ".mjs") {
                // JavaScript file - run directly
                jsPath = inputPath;
            } else {
                std::cerr << "Unknown file type: " << inputPath.extension() << std::endl;
                std::cerr << "Supported: .res, .bs.js, .js, .mjs" << std::endl;
                return 1;
            }
            
            // Check that compiled file exists
            if (!fs::exists(jsPath)) {
                std::cerr << "Compiled file not found: " << jsPath << std::endl;
                return 1;
            }
            
            // Execute the JS file
            // Read file content
            std::ifstream file(jsPath);
            if (!file) {
                std::cerr << "Cannot read file: " << jsPath << std::endl;
                return 1;
            }
            std::stringstream buffer;
            buffer << file.rdbuf();
            runtime->execute(buffer.str(), jsPath.string());
        }
        
    } catch (const resrt::JSError& e) {
        std::cerr << "JavaScript Error: " << e.what() << std::endl;
        if (!e.stack().empty()) {
            std::cerr << "Stack trace:" << std::endl;
            std::cerr << e.stack() << std::endl;
        }
        return 1;
    } catch (const std::exception& e) {
        std::cerr << "Error: " << e.what() << std::endl;
        return 1;
    }
    
    return 0;
}
