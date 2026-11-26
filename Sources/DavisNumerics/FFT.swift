import Foundation

private struct ComplexValue {
    var re: Double
    var im: Double

    static func + (a: ComplexValue, b: ComplexValue) -> ComplexValue {
        ComplexValue(re: a.re + b.re, im: a.im + b.im)
    }

    static func - (a: ComplexValue, b: ComplexValue) -> ComplexValue {
        ComplexValue(re: a.re - b.re, im: a.im - b.im)
    }

    static func * (a: ComplexValue, b: ComplexValue) -> ComplexValue {
        ComplexValue(re: a.re * b.re - a.im * b.im, im: a.re * b.im + a.im * b.re)
    }
}

public enum FFT {
    public static func transform(re: [Double], im: [Double], inverse: Bool) -> (re: [Double], im: [Double]) {
        let n = re.count
        guard n == im.count, n > 0 else { return ([], []) }
        if n == 1 { return (re, im) }
        if n & (n - 1) == 0 {
            return radix2(re: re, im: im, inverse: inverse)
        }
        return bluestein(re: re, im: im, inverse: inverse)
    }

    private static func radix2(re: [Double], im: [Double], inverse: Bool) -> (re: [Double], im: [Double]) {
        let n = re.count
        var ar = [Double](repeating: 0, count: n)
        var ai = [Double](repeating: 0, count: n)
        var j = 0
        for i in 0..<n {
            ar[i] = re[j]
            ai[i] = im[j]
            var bit = n >> 1
            while j & bit != 0 {
                j ^= bit
                bit >>= 1
            }
            j ^= bit
        }

        var length = 2
        let sign = inverse ? 1.0 : -1.0
        while length <= n {
            let half = length / 2
            let angle = sign * 2 * Double.pi / Double(length)
            let root = ComplexValue(re: cos(angle), im: sin(angle))
            var start = 0
            while start < n {
                var w = ComplexValue(re: 1, im: 0)
                for offset in 0..<half {
                    let even = ComplexValue(re: ar[start + offset], im: ai[start + offset])
                    let odd = ComplexValue(re: ar[start + offset + half], im: ai[start + offset + half]) * w
                    let sum = even + odd
                    let difference = even - odd
                    ar[start + offset] = sum.re
                    ai[start + offset] = sum.im
                    ar[start + offset + half] = difference.re
                    ai[start + offset + half] = difference.im
                    w = w * root
                }
                start += length
            }
            length *= 2
        }
        if inverse {
            for index in 0..<n {
                ar[index] /= Double(n)
                ai[index] /= Double(n)
            }
        }
        return (ar, ai)
    }

    private static func bluestein(re: [Double], im: [Double], inverse: Bool) -> (re: [Double], im: [Double]) {
        let n = re.count
        var size = 1
        while size < 2 * n - 1 { size *= 2 }
        let sign = inverse ? 1.0 : -1.0

        var ar = [Double](repeating: 0, count: size)
        var ai = [Double](repeating: 0, count: size)
        var br = [Double](repeating: 0, count: size)
        var bi = [Double](repeating: 0, count: size)
        for index in 0..<n {
            let angle = sign * Double.pi * Double(index * index) / Double(n)
            let chirp = ComplexValue(re: cos(angle), im: sin(angle))
            let value = ComplexValue(re: re[index], im: im[index]) * chirp
            ar[index] = value.re
            ai[index] = value.im

            let kernelAngle = -sign * Double.pi * Double(index * index) / Double(n)
            br[index] = cos(kernelAngle)
            bi[index] = sin(kernelAngle)
            if index > 0 {
                br[size - index] = br[index]
                bi[size - index] = bi[index]
            }
        }

        let af = radix2(re: ar, im: ai, inverse: false)
        let bf = radix2(re: br, im: bi, inverse: false)
        var cr = [Double](repeating: 0, count: size)
        var ci = [Double](repeating: 0, count: size)
        for index in 0..<size {
            let product = ComplexValue(re: af.re[index], im: af.im[index])
                * ComplexValue(re: bf.re[index], im: bf.im[index])
            cr[index] = product.re
            ci[index] = product.im
        }
        let convolution = radix2(re: cr, im: ci, inverse: true)

        var outR = [Double](repeating: 0, count: n)
        var outI = [Double](repeating: 0, count: n)
        for index in 0..<n {
            let angle = sign * Double.pi * Double(index * index) / Double(n)
            let chirp = ComplexValue(re: cos(angle), im: sin(angle))
            let value = ComplexValue(re: convolution.re[index], im: convolution.im[index]) * chirp
            outR[index] = value.re
            outI[index] = value.im
        }
        if inverse {
            for index in 0..<n {
                outR[index] /= Double(n)
                outI[index] /= Double(n)
            }
        }
        return (outR, outI)
    }
}
