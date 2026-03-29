let test = () => {
  try {
    Js.Exn.raiseError("Test error")
  } catch {
  | _ => Js.log("Caught!")
  }
}
test()
