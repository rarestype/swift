// swiftlang/swift-corelibs-libdispatch 423a756: on Linux, a read source on a pipe whose write
// end has closed fires once and never again if that one event carries both the last data and
// the hangup, and the handler reads less than everything. The handler below reads one byte per
// event, as `FileHandle.readabilityHandler` reads once per event, so it never sees EOF. Prints
// `ok` once the hangup is delivered as EOF.
import Dispatch
#if canImport(Glibc)
import Glibc
#endif

@main enum Main {
    static func main() {
        var fds: [Int32] = [0, 0]
        guard pipe(&fds) == 0 else {
            print("pipe failed")
            return
        }

        let eof: DispatchSemaphore = .init(value: 0)
        let source: any DispatchSourceRead = DispatchSource.makeReadSource(
            fileDescriptor: fds[0],
            queue: .global()
        )
        source.setEventHandler {
            var byte: UInt8 = 0
            if  read(fds[0], &byte, 1) == 0 {
                source.cancel()
            }
        }
        source.setCancelHandler {
            close(fds[0])
            eof.signal()
        }

        let message: [UInt8] = [13, 89]
        _ = write(fds[1], message, message.count)
        close(fds[1])
        source.resume()

        if  case .success = eof.wait(timeout: .now() + 5) {
            print("ok")
        } else {
            print("hung: no EOF within 5 s")
        }
    }
}
