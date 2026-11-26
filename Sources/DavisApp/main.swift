import Foundation

if CommandLine.arguments.contains("--selftest") {
    print("ok")
    exit(0)
}

DavisAppMain.main()
