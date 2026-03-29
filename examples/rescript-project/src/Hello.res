// Basic hello world
let greet = (name: string) => "Hello, " ++ name ++ "!"

let message = greet("ReScript Runtime")

Js.log(message)
