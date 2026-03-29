#include <resrt/runtime.h>
#include <iostream>

int main() {
    try {
        // Create runtime
        auto runtime = resrt::Runtime::create({
            .enable_console = true
        });
        
        if (!runtime) {
            std::cerr << "Failed to create runtime" << std::endl;
            return 1;
        }
        
        std::cout << "=== ReScript Runtime via JavaScriptCore ===" << std::endl;
        std::cout << std::endl;
        
        // Example 1: Simple arithmetic
        std::cout << "1. Simple arithmetic:" << std::endl;
        auto result = runtime->execute("40 + 2");
        std::cout << "   40 + 2 = " << result.toNumber() << std::endl;
        std::cout << std::endl;
        
        // Example 2: String operations
        std::cout << "2. String operations:" << std::endl;
        runtime->execute(R"(
            var greeting = "Hello";
            var target = "World";
            greeting + ", " + target + "!";
        )");
        std::cout << "   (Executed string concat)" << std::endl;
        std::cout << std::endl;
        
        // Example 3: Using console.log
        std::cout << "3. Console output:" << std::endl;
        runtime->execute(R"(
            console.log("   Hello from JavaScriptCore!");
            console.log("   This is running via ReScript Runtime");
        )");
        std::cout << std::endl;
        
        // Example 4: Working with objects
        std::cout << "4. Object operations:" << std::endl;
        auto obj_result = runtime->execute(R"(
            var person = {
                name: "ReScript",
                version: 12,
                features: ["types", "speed", "safety"]
            };
            person.name + " v" + person.version;
        )");
        std::cout << "   Created object: " << obj_result.toString() << std::endl;
        std::cout << std::endl;
        
        // Example 5: Array operations (Caml_array)
        std::cout << "5. Array operations (Caml_array):" << std::endl;
        runtime->execute(R"(
            var arr1 = [1, 2, 3];
            var arr2 = [4, 5, 6];
            var combined = Caml_array.caml_array_concat([arr1, arr2]);
            console.log("   Concatenated array:", combined);
            
            var sub = Caml_array.caml_array_sub(combined, 1, 3);
            console.log("   Sub array [1:3]:", sub);
        )");
        std::cout << std::endl;
        
        // Example 6: Object comparison (Caml_obj)
        std::cout << "6. Object comparison (Caml_obj):" << std::endl;
        auto cmp_result = runtime->execute(R"(
            var obj1 = { x: 1, y: 2 };
            var obj2 = { x: 1, y: 2 };
            var obj3 = { x: 1, y: 3 };
            
            var eq1 = Caml_obj.caml_obj_equal(obj1, obj2);
            var eq2 = Caml_obj.caml_obj_equal(obj1, obj3);
            
            console.log("   obj1 == obj2:", eq1);
            console.log("   obj1 == obj3:", eq2);
            "Done";
        )");
        std::cout << std::endl;
        
        std::cout << "=== All examples completed successfully! ===" << std::endl;
        
    } catch (const resrt::JSError& e) {
        std::cerr << "JavaScript Error: " << e.what() << std::endl;
        if (!e.stack().empty()) {
            std::cerr << "Stack: " << e.stack() << std::endl;
        }
        return 1;
    } catch (const std::exception& e) {
        std::cerr << "Error: " << e.what() << std::endl;
        return 1;
    }
    
    return 0;
}
