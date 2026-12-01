
import Foundation
import UIKit
import CometChatSDK

@objc @IBDesignable  
public class CometChatDate: UILabel {

    /// Layout direction state (ENG-41328): a base component, so it never has its own setting.
    let kitDirection = CometChatLayoutDirectionState()

    /// Applies the component's (or the global) direction to this view and its subviews.
    public override func layoutSubviews() {
        kitApplyLayoutDirection()
        super.layoutSubviews()
        // The direction is pushed in after the label is created; draw again so an end-aligned text moves with it.
        let isRightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
        if alignedToEnd, drawnRightToLeft != isRightToLeft { setNeedsDisplay() }
        drawnRightToLeft = isRightToLeft
    }

    
    public static var style = DateStyle() //global styling
    public lazy var style = CometChatDate.style //component level styling
    
    public var dateTimeFormatter: CometChatDateTimeFormatter?
    
    var pattern : CometChatDatePattern? = .dayDate
    var timestamp : Int? = 0
    var dateFormat: String?
    var customFormat:  String?
    
    // Padding for the label
    internal var padding = UIEdgeInsets()
    
    required init(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)!
        buildUI()
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
    }
    
    /// Set by a trailing timestamp tail: the text is drawn against the end edge of the layout direction
    /// the label sits in, not a hard-coded `.right` that stays on the right in RTL (ENG-57144).
    internal var alignedToEnd = false {
        didSet { setNeedsDisplay() }
    }

    private var drawnRightToLeft: Bool?

    public override func drawText(in rect: CGRect) {
        let paddedRect = rect.inset(by: padding)
        guard alignedToEnd else {
            super.drawText(in: paddedRect)
            return
        }
        // Measured with UILabel's own text rect: this class's override adds the padding back.
        let textWidth = super.textRect(forBounds: paddedRect, limitedToNumberOfLines: numberOfLines).width
        super.drawText(in: KitTextEdge.end.rect(narrowing: paddedRect,
                                                toTextWidth: textWidth,
                                                isRightToLeft: effectiveUserInterfaceLayoutDirection == .rightToLeft))
    }
    
    public override func willMove(toSuperview newSuperview: UIView?) {
        if newSuperview != nil {
            setupStyle()
        }
    }
    
    public override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
        let paddedBounds = bounds.inset(by: padding)
        let textRect = super.textRect(forBounds: paddedBounds, limitedToNumberOfLines: numberOfLines)
        let insetRect = CGRect(
            x: textRect.origin.x - padding.left,
            y: textRect.origin.y - padding.top,
            width: textRect.size.width + padding.left + padding.right,
            height: textRect.size.height + padding.top + padding.bottom
        )
        return insetRect
    }
    
    open func buildUI() {
        self.numberOfLines = 1
        self.lineBreakMode = .byTruncatingTail
        self.clipsToBounds = true
        self.textAlignment = .center
        // Must outrank the title/subtitle labels, which sit at the 750 default.
        self.setContentCompressionResistancePriority(.defaultHigh + 1, for: .horizontal)
    }
    
    open func setupStyle() {
        self.textColor = style.textColor
        self.font = style.textFont
        self.adjustsFontForContentSizeCategory = true
        self.layer.borderColor = style.borderColor.cgColor
        self.layer.borderWidth = style.borderWidth
        self.backgroundColor = style.backgroundColor
        self.roundViewCorners(corner: style.cornerRadius ?? .init(cornerRadius: CometChatSpacing.Radius.r1))
        
    }
    
    @discardableResult
    @objc public func set(timestamp: Int) -> CometChatDate {
        self.timestamp = timestamp
        if let customFormat = self.customFormat, !customFormat.isEmpty  {
            self.text = customFormat
            return self
        } else {
            switch self.pattern {
            case .time:
                self.text = setTime(for: timestamp)
            case .dayDate:
                self.text = setDayDate(for: timestamp)
                
            case .dayDateTime:
                self.text = setDayTime(for: timestamp)
                
            default:
                break
            }
        }
        return self
    }
    
    @discardableResult
    public func set(pattern: CometChatDatePattern) -> CometChatDate {
        self.pattern = pattern
        return self
    }
    
    
    @discardableResult
    @objc public func setCustomPattern(customPattern: @escaping (_ timestamp: Int)->(String?)) -> CometChatDate {
        if let timestamp = timestamp, let customFormat = customPattern(timestamp) {
            self.customFormat = customFormat
        }
        
        return self
        
    }
}

extension Date {
    
    func dateFromCustomString(customString: String) -> Date {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MM/dd/yyyy"
        // Parses a machine-written string: a fixed locale keeps it from failing on Arabic-Indic digits.
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        return dateFormatter.date(from: customString) ?? Date()
    }
    
    func reduceToMonthDayYear() -> Date {
        let calendar = Calendar.current
        let month = calendar.component(.month, from: self)
        let day = calendar.component(.day, from: self)
        let year = calendar.component(.year, from: self)
        let dateFormatter = DateFormatter()
        // Parses the ASCII digits written just above, to group messages by day: a fixed locale keeps
        // it from failing under Arabic-Indic digits, which would put every message on today.
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "MM/dd/yyyy"
        return dateFormatter.date(from: "\(month)/\(day)/\(year)") ?? Date()
    }
    
    
    func reduceTo_MMM_dd_yyy() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMM dd, yyyy"
        dateFormatter.locale = CometChatLocalize.formattingLocale
        
        let today = Calendar.current.startOfDay(for: Date())
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        
        if Calendar.current.isDateInToday(self) {
            return "TODAY".localize()
        } else if Calendar.current.isDateInYesterday(self) {
            return "YESTERDAY".localize()
        } else {
            return dateFormatter.string(from: self)
        }
    }

    func reduceTo(customFormate: String) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = CometChatLocalize.formattingLocale
        dateFormatter.dateFormat = customFormate
        return dateFormatter.string(from: self)
    }
    
}


extension CometChatDate {
    
    func setTime(for time: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(time))
        var secondsAgo = Int(Date().timeIntervalSince(date))
        if secondsAgo < 0 {
            secondsAgo = secondsAgo * (-1)
        }
        
        let minute = 60
        let hour = 60 * minute
        let day = 24 * hour
        
        if let formatted = dateTimeFormatter?.time?(time) {
            return formatted
        }
        
        if let dateTimeFormatter = dateTimeFormatter?.minute, secondsAgo < minute {
            return dateTimeFormatter(time)
        } else if let dateTimeFormatter = dateTimeFormatter?.minutes, secondsAgo < minute {
            return dateTimeFormatter(time)
        } else if let dateTimeFormatter = dateTimeFormatter?.hour, secondsAgo < hour {
            return dateTimeFormatter(time)
        } else if let dateTimeFormatter = dateTimeFormatter?.hours, secondsAgo < hour {
            return dateTimeFormatter(time)
        } else if let dateTimeFormatter = dateTimeFormatter?.today, secondsAgo < day {
            return dateTimeFormatter(time)
        } else if let dateTimeFormatter = dateTimeFormatter?.otherDay, secondsAgo >= day {
            return dateTimeFormatter(time)
        }
        
        let str = fetchMessagePastTime(for: date)
        return str
    }
    
    func fetchMessagePastTime(for date : Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat =  "hh:mm a"
        formatter.locale = CometChatLocalize.formattingLocale
        let strDate: String = formatter.string(from: date)
        return strDate
    }
    
    func setDayDate(for time: Int) -> String {
        let interval = TimeInterval(time)
        let calendar = Calendar.current
        let date = Date(timeIntervalSince1970: interval)
    
        if (interval == 0.0 || interval == -1 || calendar.isDateInToday(date)) {
            if let today = dateTimeFormatter?.today {
                return today(time)
            }
            return "TODAY".localize()
        }

        // Yesterday
        if calendar.isDateInYesterday(date) {
            if let yesterday = dateTimeFormatter?.yesterday {
                return yesterday(time)
            }
            return "YESTERDAY".localize()
        }

        // Within the past 7 days
        let now = Date()
        if let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now),
           date >= sevenDaysAgo && date <= now {
            if let lastWeek = dateTimeFormatter?.lastWeek {
                return lastWeek(time)
            }
        }

        // Other day (older than a week)
        if let otherDay = dateTimeFormatter?.otherDay {
            return otherDay(time)
        }

        // Final fallback if nothing is overridden
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM, yyyy"
        formatter.locale = CometChatLocalize.formattingLocale
        let strDate: String = formatter.string(from: date)
        return strDate
    }
    
    func setDayTime(for time: Int) -> String {
        
        let date       = Date(timeIntervalSince1970: TimeInterval(time))
        let dateTimeFormatterUtils = DateTimeFormatterUtils()
        var secondsAgo = Int(Date().timeIntervalSince(date))
        if secondsAgo < 0 {
            secondsAgo = secondsAgo * (-1)
        }
        
        let minute = 60
        let hour = 60 * minute
        let day = 24 * hour
        let twoDays = 2 * day
        let sevenDays = 7 * day
        
        if let formatter = dateTimeFormatterUtils.getFormattedDateFromClosures(timeStamp: time, dateTimeFormatter: dateTimeFormatter){
            return formatter
        }else{
            if secondsAgo < day {
                let day = secondsAgo/hour
                let formatter = DateFormatter()
                formatter.dateFormat = "hh:mm a"
                formatter.locale = CometChatLocalize.formattingLocale
                let strDate: String = formatter.string(from: date)
                if day == 1{
                    return strDate
                 } else {
                    return strDate
                }
            } else if secondsAgo < twoDays {
                let day = secondsAgo/day
                if day == 1 {
                    return "YESTERDAY".localize()
                 } else {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "EEE"
                    formatter.locale = CometChatLocalize.formattingLocale
                    let strDate: String = formatter.string(from: date)
                    return strDate.capitalized
                }
            } else if secondsAgo < sevenDays {
                let formatter = DateFormatter()
                formatter.dateFormat = "EEEE"
                formatter.locale = CometChatLocalize.formattingLocale
                let strDate: String = formatter.string(from: date)
                return strDate.capitalized
            } else {
                let formatter = DateFormatter()
                formatter.dateFormat = "dd/MM/yyyy"
                formatter.locale = CometChatLocalize.formattingLocale
                let strDate: String = formatter.string(from: date)
                return strDate.capitalized
            }
        }
    }
    
}
