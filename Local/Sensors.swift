import Foundation
import SharedLibrary

@main enum SensorTests {
    static func main() throws {
        print("key/dataSize/info/result/selector/arg/bytes/stride:",
              MemoryLayout<SMCParamStruct>.offset(of: \.keyInfo)!, MemoryLayout.size(ofValue: SMCParamStruct().keyInfo.dataSize),
              MemoryLayout<SMCParamStruct.SMCKeyInfoData>.size, MemoryLayout<SMCParamStruct>.offset(of: \.result)!,
              MemoryLayout<SMCParamStruct>.offset(of: \.data8)!, MemoryLayout<SMCParamStruct>.offset(of: \.data32)!,
              MemoryLayout<SMCParamStruct>.offset(of: \.bytes)!, MemoryLayout<SMCParamStruct>.stride)
        guard MemoryLayout<SMCParamStruct>.stride == 80, MemoryLayout<SMCParamStruct>.offset(of: \.bytes) == 48,
              MemoryLayout<SMCParamStruct>.offset(of: \.result) == 40 else { exit(1) }
        try SMCKit.open()
        defer { SMCKit.close() }
        print("SMC layout:", MemoryLayout<SMCParamStruct>.stride)
        print("fan count:", try SMCKit.fanCount())
        for name in ["F0Ac", "Tp01", "Tp05", "Tp09", "Tp0D", "Tp0V", "Tp0Z", "Tp1d", "Tp1h", "Tp1l", "Tp1p", "Tp1t", "Tp1x", "Tp2D", "Te05", "Te0L", "Te0P", "Tf04", "Tf09", "Tf0A", "Tg0f", "Tg0j", "Tg0b"] {
            let code = FourCharCode(fromString: name)
            guard let k = try? SMCKit.keyInformation(code), k == DataTypes.FLT,
                  let bytes = try? SMCKit.readData(SMCKey(code: code, info: k)) else { continue }
            let value = withUnsafeBytes(of: bytes) { $0.loadUnaligned(as: Float.self) }
            print(name, value)
        }
    }
}
