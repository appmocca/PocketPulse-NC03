import Foundation
import Darwin

public struct InterfaceCounters: Sendable {
    public let interfaceName: String
    public let localIP: String
    public let rxBytes: UInt64
    public let txBytes: UInt64
    public let timestamp: TimeInterval
}

public final class SystemTelemetry: @unchecked Sendable {
    private var previousCounters: InterfaceCounters?

    public init() {}

    public static func counterDelta32(current: UInt64, previous: UInt64) -> UInt64 {
        if current >= previous { return current - previous }
        let cur32 = UInt32(truncatingIfNeeded: current)
        let prev32 = UInt32(truncatingIfNeeded: previous)
        let wrapped = UInt64(cur32 &- prev32)
        return wrapped <= (1024 * 1024 * 1024) ? wrapped : 0
    }

    public func sampleSpeed(preferredSubnetPrefix: String = "192.168.0.") -> (
        downloadBps: Double,
        uploadBps: Double,
        deltaRx: UInt64,
        deltaTx: UInt64,
        localIP: String,
        interfaceName: String,
        onNC03Subnet: Bool
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        guard let current = readActiveInterface(preferredPrefix: preferredSubnetPrefix, timestamp: now) else {
            return (0, 0, 0, 0, "-", "-", false)
        }

        let onSubnet = current.localIP.hasPrefix(preferredSubnetPrefix)
        defer { previousCounters = current }

        guard let prev = previousCounters,
              prev.interfaceName == current.interfaceName,
              prev.localIP == current.localIP,
              now > prev.timestamp,
              (now - prev.timestamp) <= 10.0 else {
            return (0, 0, 0, 0, current.localIP, current.interfaceName, onSubnet)
        }

        let dt = now - prev.timestamp
        let dRx = Self.counterDelta32(current: current.rxBytes, previous: prev.rxBytes)
        let dTx = Self.counterDelta32(current: current.txBytes, previous: prev.txBytes)

        let downBps = Double(dRx) / dt
        let upBps = Double(dTx) / dt
        return (downBps, upBps, dRx, dTx, current.localIP, current.interfaceName, onSubnet)
    }

    private func readActiveInterface(preferredPrefix: String, timestamp: TimeInterval) -> InterfaceCounters? {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else { return nil }
        defer { freeifaddrs(ifaddrPtr) }

        var ipv4ByInterface: [String: String] = [:]
        var bytesByInterface: [String: (rx: UInt64, tx: UInt64)] = [:]

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            let flags = Int32(addr.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_LOOPBACK) == 0
            let name = String(cString: addr.pointee.ifa_name)

            if isUp, let sa = addr.pointee.ifa_addr {
                let family = Int32(sa.pointee.sa_family)
                if family == AF_INET {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(sa, socklen_t(sa.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                        let ip = String(cString: hostname)
                        if !ip.hasPrefix("169.254.") {
                            ipv4ByInterface[name] = ip
                        }
                    }
                } else if family == AF_LINK, let dataPtr = addr.pointee.ifa_data {
                    let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                    let prev = bytesByInterface[name] ?? (0, 0)
                    bytesByInterface[name] = (
                        rx: max(prev.rx, UInt64(ifData.ifi_ibytes)),
                        tx: max(prev.tx, UInt64(ifData.ifi_obytes))
                    )
                }
            }
            cursor = addr.pointee.ifa_next
        }

        let subnetKeys = ipv4ByInterface
            .filter { $0.value.hasPrefix(preferredPrefix) }
            .keys
            .sorted { a, b in
                if a == "en0" { return false }
                if b == "en0" { return true }
                return a < b
            }
        if let matchKey = subnetKeys.first,
           let matchIP = ipv4ByInterface[matchKey],
           let counters = bytesByInterface[matchKey] {
            return InterfaceCounters(interfaceName: matchKey, localIP: matchIP, rxBytes: counters.rx, txBytes: counters.tx, timestamp: timestamp)
        }

        let sortedCandidates = ipv4ByInterface.keys.sorted { a, b in
            if a == "en0" { return true }
            if b == "en0" { return false }
            return a < b
        }
        if let firstKey = sortedCandidates.first(where: { $0.hasPrefix("en") || $0.hasPrefix("bridge") }),
           let ip = ipv4ByInterface[firstKey],
           let counters = bytesByInterface[firstKey] {
            return InterfaceCounters(interfaceName: firstKey, localIP: ip, rxBytes: counters.rx, txBytes: counters.tx, timestamp: timestamp)
        }

        return nil
    }

    public static func inferPhysicalMedium(interfaceName: String, onNC03Subnet: Bool, snapshot: NC03Snapshot) -> PhysicalLinkMedium {
        guard onNC03Subnet || snapshot.isConnectedToNC03 else { return .standby }
        if interfaceName != "en0" && interfaceName.hasPrefix("en") {
            if snapshot.rawMGDBPreview["rt_internet_mode"]?.lowercased().contains("eth") == true {
                return .cradleLAN
            }
            return .usbDirect
        }
        if snapshot.supports6G && snapshot.is6GEnabled {
            return .wifi7_6GHz
        }
        if snapshot.is5GEnabled {
            return .wifi_5GHz
        }
        if snapshot.is24GEnabled {
            return .wifi_24GHz
        }
        return interfaceName == "en0" ? .wifi_5GHz : .lanConnected
    }

    public static func findSubnetInterfaceName(prefix: String = "192.168.0.") -> String? {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else { return nil }
        defer { freeifaddrs(ifaddrPtr) }

        var matches: [String] = []
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            let flags = Int32(addr.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_LOOPBACK) == 0
            let name = String(cString: addr.pointee.ifa_name)
            if isUp, !name.hasPrefix("utun"), let sa = addr.pointee.ifa_addr, Int32(sa.pointee.sa_family) == AF_INET {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(sa, socklen_t(sa.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostname)
                    if ip.hasPrefix(prefix) {
                        matches.append(name)
                    }
                }
            }
            cursor = addr.pointee.ifa_next
        }
        // Prefer physical/USB en* interface if multiple exist
        return matches.sorted { a, b in
            if a == "en0" { return false }
            if b == "en0" { return true }
            return a < b
        }.first
    }

    /// Direct kernel-level TCP latency check bound via IP_BOUND_IF to bypass Shadowrocket/Clash TUN (`utun*`)
    public static func measureDirectTCPLatencyMs(
        host: String,
        port: UInt16,
        bindSubnetPrefix: String = "192.168.0.",
        timeout: TimeInterval = 1.5
    ) async -> Double? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                guard let ifName = findSubnetInterfaceName(prefix: bindSubnetPrefix) else {
                    continuation.resume(returning: nil)
                    return
                }
                let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
                guard fd >= 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                defer { Darwin.close(fd) }

                var one: Int32 = 1
                _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))

                var ifIndex = if_nametoindex(ifName)
                if ifIndex > 0 {
                    _ = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &ifIndex, socklen_t(MemoryLayout<UInt32>.size))
                }

                let flags = fcntl(fd, F_GETFL, 0)
                _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

                var addr = sockaddr_in()
                addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                addr.sin_family = sa_family_t(AF_INET)
                addr.sin_port = port.bigEndian
                guard inet_pton(AF_INET, host, &addr.sin_addr) == 1 else {
                    continuation.resume(returning: nil)
                    return
                }

                let start = ProcessInfo.processInfo.systemUptime
                let connRes = withUnsafePointer(to: &addr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        Darwin.connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }

                if connRes == 0 {
                    continuation.resume(returning: (ProcessInfo.processInfo.systemUptime - start) * 1000.0)
                    return
                }
                if errno != EINPROGRESS {
                    continuation.resume(returning: nil)
                    return
                }

                var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                let waitMs = Int32(max(100, timeout * 1000.0))
                let pr = Darwin.poll(&pfd, 1, waitMs)
                guard pr > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                var soErr: Int32 = 0
                var len = socklen_t(MemoryLayout<Int32>.size)
                if getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len) == 0, soErr == 0 {
                    continuation.resume(returning: (ProcessInfo.processInfo.systemUptime - start) * 1000.0)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    public static func measureCellularWANLatencyMs(
        isChineseCarrier: Bool,
        bindSubnetPrefix: String = "192.168.0.",
        timeout: TimeInterval = 1.6
    ) async -> Double? {
        if isChineseCarrier {
            if let ms = await measureDirectTCPLatencyMs(host: "223.5.5.5", port: 443, bindSubnetPrefix: bindSubnetPrefix, timeout: timeout) {
                return ms
            }
            return await measureDirectTCPLatencyMs(host: "119.29.29.29", port: 443, bindSubnetPrefix: bindSubnetPrefix, timeout: timeout)
        } else {
            return await measureDirectTCPLatencyMs(host: "1.1.1.1", port: 443, bindSubnetPrefix: bindSubnetPrefix, timeout: timeout)
        }
    }

    public static func fetchPublicIPInfo(bindSubnetPrefix: String = "192.168.0.") async -> PublicIPInfo? {
        guard let ifName = findSubnetInterfaceName(prefix: bindSubnetPrefix) else {
            return nil
        }

        if let direct = await fetchPublicIPViaDirectSocket(ifName: ifName, timeout: 3.5) {
            return direct
        }

        guard let url = URL(string: "https://ipwho.is/") else { return nil }
        let cfg = URLSessionConfiguration.ephemeral
        cfg.connectionProxyDictionary = [:]
        cfg.timeoutIntervalForRequest = 4.0
        cfg.timeoutIntervalForResource = 5.0
        let session = URLSession(configuration: cfg)
        defer { session.finishTasksAndInvalidate() }

        var req = URLRequest(url: url)
        req.timeoutInterval = 4.0
        do {
            let (data, _) = try await session.data(for: req)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let ip = json["ip"] as? String, !ip.isEmpty {
                let cc = (json["country_code"] as? String) ?? ""
                let city = (json["city"] as? String) ?? ""
                var isp = ""
                var asn = ""
                if let conn = json["connection"] as? [String: Any] {
                    isp = (conn["isp"] as? String) ?? (conn["org"] as? String) ?? ""
                    if let asnNum = conn["asn"] as? Int {
                        asn = "AS\(asnNum)"
                    }
                }
                return PublicIPInfo(ip: ip, countryCode: cc, city: city, isp: isp, asn: asn)
            }
        } catch {}
        return nil
    }

    private static func fetchPublicIPViaDirectSocket(ifName: String, timeout: TimeInterval) async -> PublicIPInfo? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                var hints = addrinfo()
                hints.ai_family = AF_INET
                hints.ai_socktype = SOCK_STREAM
                var resPtr: UnsafeMutablePointer<addrinfo>?
                guard getaddrinfo("ip-api.com", "80", &hints, &resPtr) == 0, let firstInfo = resPtr else {
                    continuation.resume(returning: nil)
                    return
                }
                defer { freeaddrinfo(resPtr) }

                let fd = Darwin.socket(firstInfo.pointee.ai_family, firstInfo.pointee.ai_socktype, firstInfo.pointee.ai_protocol)
                guard fd >= 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                defer { Darwin.close(fd) }

                var one: Int32 = 1
                _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))

                var ifIndex = if_nametoindex(ifName)
                if ifIndex > 0 {
                    _ = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &ifIndex, socklen_t(MemoryLayout<UInt32>.size))
                }

                let flags = fcntl(fd, F_GETFL, 0)
                _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

                let deadline = ProcessInfo.processInfo.systemUptime + timeout
                let connRes = Darwin.connect(fd, firstInfo.pointee.ai_addr, firstInfo.pointee.ai_addrlen)
                if connRes != 0 {
                    if errno != EINPROGRESS {
                        continuation.resume(returning: nil)
                        return
                    }
                    let remMs = Int32(max(100, (deadline - ProcessInfo.processInfo.systemUptime) * 1000.0))
                    var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                    guard Darwin.poll(&pfd, 1, remMs) > 0 else {
                        continuation.resume(returning: nil)
                        return
                    }
                    var soErr: Int32 = 0
                    var len = socklen_t(MemoryLayout<Int32>.size)
                    guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len) == 0, soErr == 0 else {
                        continuation.resume(returning: nil)
                        return
                    }
                }

                let request = "GET /json/?fields=status,countryCode,city,isp,as,query HTTP/1.1\r\nHost: ip-api.com\r\nUser-Agent: PocketPulse/2.0 (macOS)\r\nConnection: close\r\n\r\n"
                let outgoing = Data(request.utf8)
                var sent = 0
                while sent < outgoing.count {
                    let remSec = deadline - ProcessInfo.processInfo.systemUptime
                    guard remSec > 0 else {
                        continuation.resume(returning: nil)
                        return
                    }
                    let n = outgoing.withUnsafeBytes { rawBuf -> Int in
                        guard let base = rawBuf.baseAddress else { return -1 }
                        return Darwin.send(fd, base.advanced(by: sent), outgoing.count - sent, 0)
                    }
                    if n > 0 {
                        sent += n
                    } else if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) {
                        var wpfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                        _ = Darwin.poll(&wpfd, 1, Int32(max(50, remSec * 1000.0)))
                    } else {
                        continuation.resume(returning: nil)
                        return
                    }
                }

                var rawResponse = Data()
                var headerEndOffset: Int? = nil
                var expectedContentLength: Int? = nil
                var isChunked = false
                var buffer = [UInt8](repeating: 0, count: 4096)
                let sep = Data("\r\n\r\n".utf8)
                let chunkEndMarker = Data("\r\n0\r\n\r\n".utf8)
                let chunkZeroStart = Data("0\r\n\r\n".utf8)

                readLoop: while true {
                    let remSec = deadline - ProcessInfo.processInfo.systemUptime
                    if remSec <= 0 {
                        continuation.resume(returning: nil)
                        return
                    }
                    var rpfd = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                    let pr = Darwin.poll(&rpfd, 1, Int32(max(50, remSec * 1000.0)))
                    if pr <= 0 {
                        if pr < 0 && errno == EINTR { continue }
                        break readLoop
                    }
                    let r = Darwin.recv(fd, &buffer, buffer.count, 0)
                    if r > 0 {
                        rawResponse.append(buffer, count: r)
                        if headerEndOffset == nil, let range = rawResponse.range(of: sep) {
                            headerEndOffset = range.upperBound
                            let headerStr = String(data: rawResponse.subdata(in: 0..<range.lowerBound), encoding: .utf8) ?? ""
                            for line in headerStr.components(separatedBy: "\r\n").dropFirst() {
                                let parts = line.split(separator: ":", maxSplits: 1)
                                if parts.count == 2 {
                                    let k = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
                                    let v = parts[1].trimmingCharacters(in: .whitespaces)
                                    if k == "content-length", let len = Int(v) {
                                        expectedContentLength = len
                                    } else if k == "transfer-encoding", v.lowercased().contains("chunked") {
                                        isChunked = true
                                    }
                                }
                            }
                        }
                        if let hEnd = headerEndOffset {
                            if let exp = expectedContentLength, (rawResponse.count - hEnd) >= exp {
                                break readLoop
                            }
                            if isChunked {
                                let bodySlice = rawResponse[hEnd..<rawResponse.count]
                                if bodySlice.range(of: chunkEndMarker) != nil || bodySlice.starts(with: chunkZeroStart) {
                                    break readLoop
                                }
                            }
                        }
                    } else if r == 0 {
                        break readLoop
                    } else {
                        if errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR {
                            continue
                        }
                        break readLoop
                    }
                }

                guard let hEnd = headerEndOffset else {
                    continuation.resume(returning: nil)
                    return
                }
                let headerStr = String(data: rawResponse.subdata(in: 0..<(hEnd - 4)), encoding: .utf8) ?? ""
                let statusCode = headerStr.components(separatedBy: "\r\n").first?
                    .split(separator: " ").dropFirst().first.flatMap { Int($0) } ?? 0
                guard (200...299).contains(statusCode) else {
                    continuation.resume(returning: nil)
                    return
                }

                var bodyData = rawResponse.subdata(in: hEnd..<rawResponse.count)
                if let exp = expectedContentLength, bodyData.count > exp {
                    bodyData = bodyData.subdata(in: 0..<exp)
                } else if isChunked {
                    bodyData = decodeChunkedBody(bodyData)
                }

                guard let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
                      (json["status"] as? String) == "success",
                      let ip = json["query"] as? String, !ip.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }
                let cc = (json["countryCode"] as? String) ?? ""
                let city = (json["city"] as? String) ?? ""
                let isp = (json["isp"] as? String) ?? ""
                let asRaw = (json["as"] as? String) ?? ""
                let asn = asRaw.hasPrefix("AS")
                    ? (asRaw.split(separator: " ").first.map(String.init) ?? asRaw)
                    : asRaw
                continuation.resume(returning: PublicIPInfo(ip: ip, countryCode: cc, city: city, isp: isp, asn: asn))
            }
        }
    }

    private static func decodeChunkedBody(_ data: Data) -> Data {
        var result = Data()
        var idx = 0
        let bytes = [UInt8](data)
        while idx < bytes.count {
            var lineEnd = idx
            while lineEnd + 1 < bytes.count && !(bytes[lineEnd] == 13 && bytes[lineEnd + 1] == 10) {
                lineEnd += 1
            }
            guard lineEnd + 1 < bytes.count else { break }
            let sizeStr = String(bytes: bytes[idx..<lineEnd], encoding: .ascii)?
                .split(separator: ";").first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            guard let chunkSize = Int(sizeStr, radix: 16), chunkSize > 0 else { break }
            let dataStart = lineEnd + 2
            let dataEnd = min(bytes.count, dataStart + chunkSize)
            result.append(contentsOf: bytes[dataStart..<dataEnd])
            idx = dataEnd + 2
        }
        return result
    }
}
