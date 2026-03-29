# Examples

# Hello World
add_executable(hello_world hello_world/main.cpp)
target_link_libraries(hello_world PRIVATE resrt)

# Simple ReScript execution
add_executable(rescript_exec rescript_exec/main.cpp)
target_link_libraries(rescript_exec PRIVATE resrt)
