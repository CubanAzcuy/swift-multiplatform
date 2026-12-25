/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

// Modified for SwiftMultiplatform: translated to Swift. ContentType.kt, ContentDataType.kt and FillableData.kt with their Android halves.
#if canImport(UIKit)
import UIKit
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a field holds, for autofill services: Android's autofill hints.
public struct ContentType: Hashable {
    public let contentHints: [String]
    public init(_ contentHint: String) { contentHints = [contentHint] }
    private init(hints: [String]) { contentHints = hints }
    public static func + (a: ContentType, b: ContentType) -> ContentType { ContentType(hints: a.contentHints + b.contentHints.filter { !a.contentHints.contains($0) }) }

    public static let Username = ContentType("username"), Password = ContentType("password"), EmailAddress = ContentType("emailAddress")
    public static let NewUsername = ContentType("newUsername"), NewPassword = ContentType("newPassword")
    public static let PostalAddress = ContentType("postalAddress"), PostalCode = ContentType("postalCode")
    public static let CreditCardNumber = ContentType("creditCardNumber"), CreditCardSecurityCode = ContentType("creditCardSecurityCode")
    public static let CreditCardExpirationDate = ContentType("creditCardExpirationDate"), CreditCardExpirationMonth = ContentType("creditCardExpirationMonth")
    public static let CreditCardExpirationYear = ContentType("creditCardExpirationYear"), CreditCardExpirationDay = ContentType("creditCardExpirationDay")
    public static let AddressCountry = ContentType("addressCountry"), AddressRegion = ContentType("addressRegion"), AddressLocality = ContentType("addressLocality")
    public static let AddressStreet = ContentType("streetAddress"), AddressAuxiliaryDetails = ContentType("extendedAddress"), PostalCodeExtended = ContentType("extendedPostalCode")
    public static let PersonFullName = ContentType("personName"), PersonFirstName = ContentType("personGivenName"), PersonLastName = ContentType("personFamilyName")
    public static let PersonMiddleName = ContentType("personMiddleName"), PersonMiddleInitial = ContentType("personMiddleInitial")
    public static let PersonNamePrefix = ContentType("personNamePrefix"), PersonNameSuffix = ContentType("personNameSuffix")
    public static let PhoneNumber = ContentType("phoneNumber"), PhoneNumberDevice = ContentType("phoneNumberDevice")
    public static let PhoneCountryCode = ContentType("phoneCountryCode"), PhoneNumberNational = ContentType("phoneNational")
    public static let Gender = ContentType("gender"), BirthDateFull = ContentType("birthDateFull"), BirthDateDay = ContentType("birthDateDay")
    public static let BirthDateMonth = ContentType("birthDateMonth"), BirthDateYear = ContentType("birthDateYear"), SmsOtpCode = ContentType("smsOTPCode")
}

/// The numbers are View.AUTOFILL_TYPE_*.
public struct ContentDataType: Hashable {
    public let dataType: Int
    public init(_ dataType: Int) { self.dataType = dataType }
    public static let None = ContentDataType(0), Text = ContentDataType(1), Toggle = ContentDataType(2), List = ContentDataType(3), Date = ContentDataType(4)
}

/// A value an autofill service fills in.
public struct FillableData: Equatable {
    public var textValue: String?
    public var booleanValue: Bool?
    public var listIndexValue: Int?
    public var dateMillisValue: Int64?
    public static func createFromText(_ v: String) -> FillableData { FillableData(textValue: trimToSafeLength(v)) }
    /// AutofillUtils.android.kt: services get at most MAX_AUTOFILL_TEXT_LENGTH units.
    static func trimToSafeLength(_ v: String) -> String {
        #if os(Android)
        let units = v.utf16
        guard units.count > 5000 else { return v }
        var size = 5000
        if UTF16.isLeadSurrogate(units[units.index(units.startIndex, offsetBy: size - 1)]) { size -= 1 }
        return String(decoding: units.prefix(size), as: UTF16.self)
        #else
        return v
        #endif
    }
    public static func createFromBoolean(_ v: Bool) -> FillableData { FillableData(booleanValue: v) }
    public static func createFromListIndex(_ v: Int) -> FillableData { FillableData(listIndexValue: v) }
    public static func createFromDateMillis(_ v: Int64) -> FillableData { FillableData(dateMillisValue: v) }
    public func getListIndexOrDefault(_ d: Int) -> Int { listIndexValue ?? d }
    public func getDateMillisOrDefault(_ d: Int64) -> Int64 { dateMillisValue ?? d }
}

#if canImport(UIKit)
extension ContentType {
    /// The first of the hints that UIKit has a type for.
    var uiTextContentType: UITextContentType? { contentHints.lazy.compactMap { Self.uiKit[$0] }.first }
    private static let uiKit: [String: UITextContentType] = [
        "username": .username, "newUsername": .username, "password": .password, "newPassword": .newPassword, "smsOTPCode": .oneTimeCode,
        "emailAddress": .emailAddress, "phoneNumber": .telephoneNumber, "phoneNumberDevice": .telephoneNumber, "phoneNational": .telephoneNumber,
        "personName": .name, "personGivenName": .givenName, "personFamilyName": .familyName, "personMiddleName": .middleName,
        "personNamePrefix": .namePrefix, "personNameSuffix": .nameSuffix,
        "postalAddress": .fullStreetAddress, "streetAddress": .streetAddressLine1, "extendedAddress": .streetAddressLine2,
        "addressLocality": .addressCity, "addressRegion": .addressState, "addressCountry": .countryName, "postalCode": .postalCode, "extendedPostalCode": .postalCode,
        "creditCardNumber": .creditCardNumber, "creditCardSecurityCode": .creditCardSecurityCode, "creditCardExpirationDate": .creditCardExpiration,
        "creditCardExpirationMonth": .creditCardExpirationMonth, "creditCardExpirationYear": .creditCardExpirationYear,
        "birthDateFull": .birthdate, "birthDateDay": .birthdateDay, "birthDateMonth": .birthdateMonth, "birthDateYear": .birthdateYear,
    ]
}
#endif
#endif
