import Foundation

enum MyError: Error {
  case notFound(String)
  case runtimeError(String)
  case unknown(Error)
}

enum Loadable<Data> {
  case loading
  case loaded(Data)
  case failed(MyError)
}

let formatter = RelativeDateTimeFormatter()
