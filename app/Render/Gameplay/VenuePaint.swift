import UIKit

extension Cutaway {
    /// Seat art faces right. Rotate the whole pad and its low bolster as a
    /// unit so the orientation cue survives an empty seat or a swap.
    func upholster(front: Bool) {
        let fabric: Int
        switch venue {
        case .bus: fabric = front ? 0x197B78 : 0x287474
        case .ferry: fabric = front ? 0x27659A : 0x2B878F
        case .cafe: fabric = front ? 0x6F934C : 0xAB5C36
        case .wedding: fabric = front ? 0xB94847 : 0xAA3E46
        case .theater: fabric = front ? 0xC92D3F : 0xAB2647
        case .concert: fabric = front ? 0x348F9A : 0x19798D
        }
        rect(14, 22, 253, 206, 52, ink, 0.53)
        rect(5, 5, 254, 212, 50, ink)
        rect(10, 8, 244, 193, 46, brass)
        rect(15, 14, 234, 178, 42, 0x8B4C2C)
        let pad = CGRect(x: 43, y: 23, width: 198, height: 163)
        box(pad.offsetBy(dx: 3, dy: 7), 34, ink)
        wash(pad, 34, fabric, ink)
        box(pad.insetBy(dx: 5, dy: 5), 28, fabric)
        wash(pad.insetBy(dx: 7, dy: 6), 28, cream, fabric, alpha: 0.33)
        rect(67, 33, 151, 10, 5, cream, 0.23)
        for x: CGFloat in [110, 174] {
            for y: CGFloat in [76, 138] {
                oval(x - 10, y - 6, 20, 16, cream, 0.38)
                disc(x, y - 2, 9, ink, 0.38)
                disc(x, y - 4, 4, cream, 0.55)
            }
        }
        // Thirty percent of the tall back's unprojected depth.
        rect(25, 13, 56, 188, 21, ink, 0.26)
        rect(1, 3, 67, 201, 24, ink)
        wash(CGRect(x: 7, y: 9, width: 55, height: 183), 18, cream, brass)
        rect(12, 14, 44, 170, 15, fabric)
        rect(16, 20, 13, 156, 6, cream, 0.27)
        for y: CGFloat in [16, 174] {
            rect(5, y, 112, 25, 12, ink)
            rect(8, y + 2, 103, 17, 8, brass)
            rect(12, y + 4, 88, 6, 3, cream)
            disc(93, y + 11, 6, ink, 0.63)
        }
    }

    func walker() {
        for x: CGFloat in [10, 97] {
            oval(x, 9, 63, 70, ink)
            oval(x + 4, 16, 55, 57, 0xDE977F)
            oval(x + 6, 188, 45, 17, ink)
        }
        rect(30, 93, 110, 98, 32, trim)
        oval(17, 34, 138, 100, ink)
        oval(23, 38, 127, 90, 0xCA9868)
        oval(65, 77, 60, 45, cream)
        for x: CGFloat in [57, 112] { oval(x, 65, 13, 18, ink) }
        oval(84, 81, 24, 16, ink)
        rect(25, 121, 124, 18, 8, brass)
    }

    /// One seamless, scrolling strip. Keep the water/road band quiet. The
    /// walkers, lamps and passing landmarks occupy only the outer verges.
    func street() {
        let a: Int, b: Int
        switch venue {
        case .ferry: (a, b) = (0x809599, 0xABBABD)
        case .theater: (a, b) = (0x6D666B, 0x898183)
        case .concert: (a, b) = (0x5E626B, 0x817880)
        case .wedding: (a, b) = (0xA9B09D, 0xB6BEAB)
        case .cafe: (a, b) = (0xB7AFA4, 0xD2C9B9)
        case .bus: (a, b) = (0xA8AF98, 0xBAADA3)
        }
        wash(CGRect(x: 0, y: 0, width: 960, height: 2100), 0, a, b)
        let road = venue == .bus || venue == .cafe
        if road {
            rect(0, 338, 960, 1424, 0, b)
            for y: CGFloat in [211, 1764] {
                for i in 0..<6 {
                    let x = CGFloat(i * 160)
                    rect(x, y, 158, 124, 6, 0xC8BDB0)
                    rect(x + 4, y + 4, 150, 105, 5, 0xDDD4C3)
                    rect(x + 9, y + 10, 102, 6, 3, cream, 0.48)
                }
            }
            rect(0, 338, 960, 12, 0, 0x857D73, 0.73)
            if venue == .bus {
                for y: CGFloat in [403, 1692] {
                    rect(125, y, 319, 16, 7, 0xF9EEE1, 0.78)
                    rect(605, y, 319, 16, 7, 0xF9EEE1, 0.78)
                }
            }
        }
        for i in 0..<247 {
            let x = CGFloat(i * 397 % 913)
            let y = CGFloat(i * 227 % 2077)
            let width = CGFloat(i * 151 % 64) + 15
            rect(x, y, min(960 - x, width), 4 + CGFloat(i % 5), 4, i.isMultiple(of: 3) ? cream : ink, 0.056)
        }
        if venue == .ferry {
            for i in 0..<70 {
                let x = CGFloat(i * 439 % 820)
                let y = CGFloat(i * 797 % 2080)
                oval(x, y, 117, 11, 0xE6F7F3, 0.39)
                oval(x + 47, y + 15, 92, 5, 0xE6F7F3, 0.47)
            }
        }
        if road || venue == .wedding {
            for i in 0..<36 {
                let x = CGFloat(i * 211 % 891) + 34
                let y = CGFloat(i * 97 % 129) + (i.isMultiple(of: 2) ? 38 : 1924)
                oval(x - 29, y + 6, 49, 20, 0x84917F, 0.62)
                oval(x - 31, y - 4, 26, 19, 0x9BA692, 0.73)
                disc(x, y, 11, i.isMultiple(of: 3) ? 0xE8E2C8 : 0xF7F1E3, 0.87)
                disc(x, y, 5, 0xDDAC72)
            }
        }
    }
}
