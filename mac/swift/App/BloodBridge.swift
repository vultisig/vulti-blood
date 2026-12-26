// Written by mac/swift/App/bridge.py. Do not edit. NEVER COMPILED (../README.md).
//
// 94 of vulti-ffi's functions under their own names, answered by Blood; BloodCore.swift says
// what happens when a call fails, and has the functions that are not one to one.
// The conversions copy every field; a String or Data they make cannot be wiped.
#if VULTI_BLOOD
import Foundation

public func defaultPasswordStyle() -> PasswordStyle {
    BloodCore.answer("defaultPasswordStyle", { try toApp(VBMac.defaultPasswordStyle()) }, orElse: { rustDefaultPasswordStyle() })
}

public func generatePassword(style: PasswordStyle) throws -> String {
    try BloodCore.answer("generatePassword", { try VBMac.generatePassword(style: toBlood(style)) }, else: { try rustGeneratePassword(style: style) })
}

public func passwordStrength(style: PasswordStyle) -> String {
    BloodCore.answer("passwordStrength", { try VBMac.passwordStrength(style: toBlood(style)) }, orElse: { rustPasswordStrength(style: style) })
}

public func parseOtpauth(uri: String) throws -> Totp {
    try BloodCore.answer("parseOtpauth", { try toApp(VBMac.parseOtpauth(uri: uri)) }, else: { try rustParseOtpauth(uri: uri) })
}

public func totpFromSecret(secret: String, issuer: String, account: String) throws -> Totp {
    try BloodCore.answer("totpFromSecret", { try toApp(VBMac.totpFromSecret(secret: secret, issuer: issuer, account: account)) }, else: { try rustTotpFromSecret(secret: secret, issuer: issuer, account: account) })
}

public func totpFixedValue(value: String) -> Totp? {
    BloodCore.answer("totpFixedValue", { try VBMac.totpFixedValue(value: value).map { toApp($0) } }, orElse: { rustTotpFixedValue(value: value) })
}

public func totpJoin(mine: Totp, theirs: Totp) throws -> Totp {
    try BloodCore.answer("totpJoin", { try toApp(VBMac.totpJoin(mine: toBlood(mine), theirs: toBlood(theirs))) }, else: { try rustTotpJoin(mine: mine, theirs: theirs) })
}

public func totpCode(totp: Totp, unixSeconds: UInt64) throws -> TotpCode {
    try BloodCore.answer("totpCode", { try toApp(VBMac.totpCode(totp: toBlood(totp), unixSeconds: unixSeconds)) }, else: { try rustTotpCode(totp: totp, unixSeconds: unixSeconds) })
}

public func changePasswordUrl(host: String) -> String? {
    BloodCore.answer("changePasswordUrl", { try VBMac.changePasswordUrl(host: host) }, orElse: { rustChangePasswordUrl(host: host) })
}

public func sshDescribe(data: Data, key: Data) throws -> SshRequest {
    try BloodCore.answer("sshDescribe", { try toApp(VBMac.sshDescribe(data: data, key: key)) }, else: { try rustSshDescribe(data: data, key: key) })
}

public func sshDeviceKey(x963: Data) throws -> Data {
    try BloodCore.answer("sshDeviceKey", { try VBMac.sshDeviceKey(x963: x963) }, else: { try rustSshDeviceKey(x963: x963) })
}

public func sshDeviceSignature(der: Data) throws -> Data {
    try BloodCore.answer("sshDeviceSignature", { try VBMac.sshDeviceSignature(der: der) }, else: { try rustSshDeviceSignature(der: der) })
}

public func sshAuthorizedKey(blob: Data, comment: String) throws -> String {
    try BloodCore.answer("sshAuthorizedKey", { try VBMac.sshAuthorizedKey(blob: blob, comment: comment) }, else: { try rustSshAuthorizedKey(blob: blob, comment: comment) })
}

public func sshKeyBlob(line: String) throws -> Data {
    try BloodCore.answer("sshKeyBlob", { try VBMac.sshKeyBlob(line: line) }, else: { try rustSshKeyBlob(line: line) })
}

public func sshFingerprint(blob: Data) -> String {
    BloodCore.answer("sshFingerprint", { try VBMac.sshFingerprint(blob: blob) }, orElse: { rustSshFingerprint(blob: blob) })
}

public func sshKeyIdField() -> String {
    BloodCore.answer("sshKeyIdField", { try VBMac.sshKeyIdField() }, orElse: { rustSshKeyIdField() })
}

public func sshSignerField() -> String {
    BloodCore.answer("sshSignerField", { try VBMac.sshSignerField() }, orElse: { rustSshSignerField() })
}

public func sshSignerTwo() -> String {
    BloodCore.answer("sshSignerTwo", { try VBMac.sshSignerTwo() }, orElse: { rustSshSignerTwo() })
}

public func sshAgentBodyLength(header: Data) -> UInt32? {
    BloodCore.answer("sshAgentBodyLength", { try VBMac.sshAgentBodyLength(header: header) }, orElse: { rustSshAgentBodyLength(header: header) })
}

public func sshAgentRequest(body: Data) -> SshAgentRequest {
    BloodCore.answer("sshAgentRequest", { try toApp(VBMac.sshAgentRequest(body: body)) }, orElse: { rustSshAgentRequest(body: body) })
}

public func sshAgentIdentities(keys: [SshIdentity]) -> Data {
    BloodCore.answer("sshAgentIdentities", { try VBMac.sshAgentIdentities(keys: keys.map { toBlood($0) }) }, orElse: { rustSshAgentIdentities(keys: keys) })
}

public func sshAgentSignature(signature: Data) -> Data {
    BloodCore.answer("sshAgentSignature", { try VBMac.sshAgentSignature(signature: signature) }, orElse: { rustSshAgentSignature(signature: signature) })
}

public func sshAgentFailure() -> Data {
    BloodCore.answer("sshAgentFailure", { try VBMac.sshAgentFailure() }, orElse: { rustSshAgentFailure() })
}

public func emergencyDeviceId() -> UInt8 {
    BloodCore.answer("emergencyDeviceId", { try VBMac.emergencyDeviceId() }, orElse: { rustEmergencyDeviceId() })
}

public func spareKeyId() -> UInt8 {
    BloodCore.answer("spareKeyId", { try VBMac.spareKeyId() }, orElse: { rustSpareKeyId() })
}

public func minPassphraseLength() -> UInt32 {
    BloodCore.answer("minPassphraseLength", { try VBMac.minPassphraseLength() }, orElse: { rustMinPassphraseLength() })
}

public func emergencyMembers(participants: Data) -> Data {
    BloodCore.answer("emergencyMembers", { try VBMac.emergencyMembers(participants: participants) }, orElse: { rustEmergencyMembers(participants: participants) })
}

public func decoyEmergencyCode(epoch: UInt32, passphrase: String, vaultName: String) throws -> String {
    try BloodCore.answer("decoyEmergencyCode", { try VBMac.decoyEmergencyCode(epoch: epoch, passphrase: passphrase, vaultName: vaultName) }, else: { try rustDecoyEmergencyCode(epoch: epoch, passphrase: passphrase, vaultName: vaultName) })
}

public func decoyEmergencyKey(epoch: UInt32, passphrase: String, vaultName: String) throws -> String {
    try BloodCore.answer("decoyEmergencyKey", { try VBMac.decoyEmergencyKey(epoch: epoch, passphrase: passphrase, vaultName: vaultName) }, else: { try rustDecoyEmergencyKey(epoch: epoch, passphrase: passphrase, vaultName: vaultName) })
}

public func emergencyDecoySealed() -> Data {
    BloodCore.answer("emergencyDecoySealed", { try VBMac.emergencyDecoySealed() }, orElse: { rustEmergencyDecoySealed() })
}

public func isEmergencyKey(text: String) -> Bool {
    BloodCore.answer("isEmergencyKey", { try VBMac.isEmergencyKey(text: text) }, orElse: { rustIsEmergencyKey(text: text) })
}

public func cosignerFirstId() -> UInt8 {
    BloodCore.answer("cosignerFirstId", { try VBMac.cosignerFirstId() }, orElse: { rustCosignerFirstId() })
}

public func cosignerLastId() -> UInt8 {
    BloodCore.answer("cosignerLastId", { try VBMac.cosignerLastId() }, orElse: { rustCosignerLastId() })
}

public func isCosignerId(id: UInt8) -> Bool {
    BloodCore.answer("isCosignerId", { try VBMac.isCosignerId(id: id) }, orElse: { rustIsCosignerId(id: id) })
}

public func newEnrollSeed() -> Data {
    BloodCore.answer("newEnrollSeed", { try VBMac.newEnrollSeed() }, orElse: { rustNewEnrollSeed() })
}

public func sealEnrollPart(part: Data, cosignerKey: Data) throws -> Data {
    try BloodCore.answer("sealEnrollPart", { try VBMac.sealEnrollPart(part: part, cosignerKey: cosignerKey) }, else: { try rustSealEnrollPart(part: part, cosignerKey: cosignerKey) })
}

public func isCodeTransfer(text: String) -> Bool {
    BloodCore.answer("isCodeTransfer", { try VBMac.isCodeTransfer(text: text) }, orElse: { rustIsCodeTransfer(text: text) })
}

public func parseCodeTransfer(uri: String) throws -> ImportedCodes {
    try BloodCore.answer("parseCodeTransfer", { try toApp(VBMac.parseCodeTransfer(uri: uri)) }, else: { try rustParseCodeTransfer(uri: uri) })
}

public func parseCodeExport(data: Data) throws -> ImportedCodes {
    try BloodCore.answer("parseCodeExport", { try toApp(VBMac.parseCodeExport(data: data)) }, else: { try rustParseCodeExport(data: data) })
}

public func planCodeImport(entries: [Entry], codes: [Totp]) -> [CodePlacement] {
    BloodCore.answer("planCodeImport", { try VBMac.planCodeImport(entries: entries.map { toBlood($0) }, codes: codes.map { toBlood($0) }).map { toApp($0) } }, orElse: { rustPlanCodeImport(entries: entries, codes: codes) })
}

public func loginsCsv(entries: [Entry]) -> String {
    BloodCore.answer("loginsCsv", { try VBMac.loginsCsv(entries: entries.map { toBlood($0) }) }, orElse: { rustLoginsCsv(entries: entries) })
}

public func loginLabels() -> [String] {
    BloodCore.answer("loginLabels", { try VBMac.loginLabels() }, orElse: { rustLoginLabels() })
}

public func loginLabelName(label: String) -> String {
    BloodCore.answer("loginLabelName", { try VBMac.loginLabelName(label: label) }, orElse: { rustLoginLabelName(label: label) })
}

public func cleanLabel(text: String) -> String? {
    BloodCore.answer("cleanLabel", { try VBMac.cleanLabel(text: text) }, orElse: { rustCleanLabel(text: text) })
}

public func labelMenu(inUse: [String]) -> [String] {
    BloodCore.answer("labelMenu", { try VBMac.labelMenu(inUse: inUse) }, orElse: { rustLabelMenu(inUse: inUse) })
}

public func secondFactorMethods() -> [String] {
    BloodCore.answer("secondFactorMethods", { try VBMac.secondFactorMethods() }, orElse: { rustSecondFactorMethods() })
}

public func secondFactorLabel(method: String) -> String {
    BloodCore.answer("secondFactorLabel", { try VBMac.secondFactorLabel(method: method) }, orElse: { rustSecondFactorLabel(method: method) })
}

public func cleanAltHosts(host: String, alt: [String]) -> [String] {
    BloodCore.answer("cleanAltHosts", { try VBMac.cleanAltHosts(host: host, alt: alt) }, orElse: { rustCleanAltHosts(host: host, alt: alt) })
}

public func withNoteLine(notes: String, line: String) -> String {
    BloodCore.answer("withNoteLine", { try VBMac.withNoteLine(notes: notes, line: line) }, orElse: { rustWithNoteLine(notes: notes, line: line) })
}

public func withPasswordHistory(previous: Entry, edited: Entry, now: UInt64) -> Entry {
    BloodCore.answer("withPasswordHistory", { try toApp(VBMac.withPasswordHistory(previous: toBlood(previous), edited: toBlood(edited), now: now)) }, orElse: { rustWithPasswordHistory(previous: previous, edited: edited, now: now) })
}

public func usesEntry(device: UInt8, usage: [UsageRecord], own: [RecentUse], at: UInt64) -> Entry? {
    BloodCore.answer("usesEntry", { try VBMac.usesEntry(device: device, usage: usage.map { toBlood($0) }, own: own.map { toBlood($0) }, at: at).map { toApp($0) } }, orElse: { rustUsesEntry(device: device, usage: usage, own: own, at: at) })
}

public func entryUsage(usage: [UsageRecord], id: String, now: UInt64) -> EntryUsage {
    BloodCore.answer("entryUsage", { try toApp(VBMac.entryUsage(usage: usage.map { toBlood($0) }, id: id, now: now)) }, orElse: { rustEntryUsage(usage: usage, id: id, now: now) })
}

public func recentEntry(device: UInt8, uses: [RecentUse], at: UInt64) throws -> Entry {
    try BloodCore.answer("recentEntry", { try toApp(VBMac.recentEntry(device: device, uses: uses.map { toBlood($0) }, at: at)) }, else: { try rustRecentEntry(device: device, uses: uses, at: at) })
}

public func itemKinds() -> [ItemKind] {
    BloodCore.answer("itemKinds", { try VBMac.itemKinds().map { toApp($0) } }, orElse: { rustItemKinds() })
}

public func itemTitle(item: Item) -> String {
    BloodCore.answer("itemTitle", { try VBMac.itemTitle(item: toBlood(item)) }, orElse: { rustItemTitle(item: item) })
}

public func itemPhotoLabel(item: Item) -> String {
    BloodCore.answer("itemPhotoLabel", { try VBMac.itemPhotoLabel(item: toBlood(item)) }, orElse: { rustItemPhotoLabel(item: item) })
}

public func itemSearchText(item: Item) -> String {
    BloodCore.answer("itemSearchText", { try VBMac.itemSearchText(item: toBlood(item)) }, orElse: { rustItemSearchText(item: item) })
}

public func itemPhotos(item: Item) -> [String] {
    BloodCore.answer("itemPhotos", { try VBMac.itemPhotos(item: toBlood(item)) }, orElse: { rustItemPhotos(item: item) })
}

public func itemWithPhotos(item: Item, ids: [String]) -> Item {
    BloodCore.answer("itemWithPhotos", { try toApp(VBMac.itemWithPhotos(item: toBlood(item), ids: ids)) }, orElse: { rustItemWithPhotos(item: item, ids: ids) })
}

public func wifiQr(item: Item) -> String? {
    BloodCore.answer("wifiQr", { try VBMac.wifiQr(item: toBlood(item)) }, orElse: { rustWifiQr(item: item) })
}

public func wifiFromQr(text: String) -> Item? {
    BloodCore.answer("wifiFromQr", { try VBMac.wifiFromQr(text: text).map { toApp($0) } }, orElse: { rustWifiFromQr(text: text) })
}

public func idFromBarcode(text: String) -> Item? {
    BloodCore.answer("idFromBarcode", { try VBMac.idFromBarcode(text: text).map { toApp($0) } }, orElse: { rustIdFromBarcode(text: text) })
}

public func idFromPrintedText(front: [String], back: [String]) -> Item? {
    BloodCore.answer("idFromPrintedText", { try VBMac.idFromPrintedText(front: front, back: back).map { toApp($0) } }, orElse: { rustIdFromPrintedText(front: front, back: back) })
}

public func emergencyGalleryCount() -> UInt32 {
    BloodCore.answer("emergencyGalleryCount", { try VBMac.emergencyGalleryCount() }, orElse: { rustEmergencyGalleryCount() })
}

public func emergencyGalleryPicture(index: UInt32, width: UInt32, height: UInt32) -> Data {
    BloodCore.answer("emergencyGalleryPicture", { try VBMac.emergencyGalleryPicture(index: index, width: width, height: height) }, orElse: { rustEmergencyGalleryPicture(index: index, width: width, height: height) })
}

public func emergencyGalleryStyle(index: UInt32) -> String {
    BloodCore.answer("emergencyGalleryStyle", { try VBMac.emergencyGalleryStyle(index: index) }, orElse: { rustEmergencyGalleryStyle(index: index) })
}

public func sealFile(plaintext: Data) throws -> SealedFile {
    try BloodCore.answer("sealFile", { try toApp(VBMac.sealFile(plaintext: plaintext)) }, else: { try rustSealFile(plaintext: plaintext) })
}

public func openFile(file: FileRef, blob: Data) throws -> Data {
    try BloodCore.answer("openFile", { try VBMac.openFile(file: toBlood(file), blob: blob) }, else: { try rustOpenFile(file: file, blob: blob) })
}

public func folderPath(folder: String) -> String {
    BloodCore.answer("folderPath", { try VBMac.folderPath(folder: folder) }, orElse: { rustFolderPath(folder: folder) })
}

public func fileBlobId(blob: Data) -> String {
    BloodCore.answer("fileBlobId", { try VBMac.fileBlobId(blob: blob) }, orElse: { rustFileBlobId(blob: blob) })
}

public func isFileBlobId(id: String) -> Bool {
    BloodCore.answer("isFileBlobId", { try VBMac.isFileBlobId(id: id) }, orElse: { rustIsFileBlobId(id: id) })
}

public func maxFileSize() -> UInt64 {
    BloodCore.answer("maxFileSize", { try VBMac.maxFileSize() }, orElse: { rustMaxFileSize() })
}

public func maxBlobSize() -> UInt64 {
    BloodCore.answer("maxBlobSize", { try VBMac.maxBlobSize() }, orElse: { rustMaxBlobSize() })
}

public func normalizeHost(host: String) throws -> String {
    try BloodCore.answer("normalizeHost", { try VBMac.normalizeHost(host: host) }, else: { try rustNormalizeHost(host: host) })
}

public func siteClean(address: String) -> String {
    BloodCore.answer("siteClean", { try VBMac.siteClean(address: address) }, orElse: { rustSiteClean(address: address) })
}

public func siteToStore(address: String) -> String {
    BloodCore.answer("siteToStore", { try VBMac.siteToStore(address: address) }, orElse: { rustSiteToStore(address: address) })
}

public func siteWithoutWww(host: String) -> String {
    BloodCore.answer("siteWithoutWww", { try VBMac.siteWithoutWww(host: host) }, orElse: { rustSiteWithoutWww(host: host) })
}

public func siteLookup(address: String) -> String? {
    BloodCore.answer("siteLookup", { try VBMac.siteLookup(address: address) }, orElse: { rustSiteLookup(address: address) })
}

public func siteOfLogin(host: String) -> String? {
    BloodCore.answer("siteOfLogin", { try VBMac.siteOfLogin(host: host) }, orElse: { rustSiteOfLogin(host: host) })
}

public func siteLabels(host: String) -> SiteLabels {
    BloodCore.answer("siteLabels", { try toApp(VBMac.siteLabels(host: host)) }, orElse: { rustSiteLabels(host: host) })
}

public func backupPreambleLength() -> UInt64 {
    BloodCore.answer("backupPreambleLength", { try VBMac.backupPreambleLength() }, orElse: { rustBackupPreambleLength() })
}

public func backupHeaderLength(preamble: Data) throws -> UInt64 {
    try BloodCore.answer("backupHeaderLength", { try VBMac.backupHeaderLength(preamble: preamble) }, else: { try rustBackupHeaderLength(preamble: preamble) })
}

public func foldersInOrder(paths: [String]) -> [String] {
    BloodCore.answer("foldersInOrder", { try VBMac.foldersInOrder(paths: paths) }, orElse: { rustFoldersInOrder(paths: paths) })
}

public func foldersInside(folder: String, paths: [String]) -> [String] {
    BloodCore.answer("foldersInside", { try VBMac.foldersInside(folder: folder, paths: paths) }, orElse: { rustFoldersInside(folder: folder, paths: paths) })
}

public func folderMoved(path: String, from: String, to: String) -> String {
    BloodCore.answer("folderMoved", { try VBMac.folderMoved(path: path, from: from, to: to) }, orElse: { rustFolderMoved(path: path, from: from, to: to) })
}

public func folderNamed(parent: String, name: String, taken: [String], same: String?) -> String? {
    BloodCore.answer("folderNamed", { try VBMac.folderNamed(parent: parent, name: name, taken: taken, same: same) }, orElse: { rustFolderNamed(parent: parent, name: name, taken: taken, same: same) })
}

public func fileType(name: String) -> String {
    BloodCore.answer("fileType", { try VBMac.fileType(name: name) }, orElse: { rustFileType(name: name) })
}

public func fileSize(bytes: UInt64, point: String) -> String {
    BloodCore.answer("fileSize", { try VBMac.fileSize(bytes: bytes, point: point) }, orElse: { rustFileSize(bytes: bytes, point: point) })
}

public func titleLetter(title: String) -> String {
    BloodCore.answer("titleLetter", { try VBMac.titleLetter(title: title) }, orElse: { rustTitleLetter(title: title) })
}

public func maxPasswordImport() -> UInt64 {
    BloodCore.answer("maxPasswordImport", { try VBMac.maxPasswordImport() }, orElse: { rustMaxPasswordImport() })
}

public func importNotIn(existing: [Entry], entries: [Entry]) -> [UInt32] {
    BloodCore.answer("importNotIn", { try VBMac.importNotIn(existing: existing.map { toBlood($0) }, entries: entries.map { toBlood($0) }) }, orElse: { rustImportNotIn(existing: existing, entries: entries) })
}

public func newLogin(site: String, username: String, password: String, notes: String, quick: Bool, totp: Totp?, loginPage: String, now: UInt64) -> Entry {
    BloodCore.answer("newLogin", { try toApp(VBMac.newLogin(site: site, username: username, password: password, notes: notes, quick: quick, totp: totp.map { toBlood($0) }, loginPage: loginPage, now: now)) }, orElse: { rustNewLogin(site: site, username: username, password: password, notes: notes, quick: quick, totp: totp, loginPage: loginPage, now: now) })
}

public func normalizeLoginUrl(address: String, site: String) -> String? {
    BloodCore.answer("normalizeLoginUrl", { try VBMac.normalizeLoginUrl(address: address, site: site) }, orElse: { rustNormalizeLoginUrl(address: address, site: site) })
}

public func openSiteUrl(host: String, loginUrl: String?) -> String? {
    BloodCore.answer("openSiteUrl", { try VBMac.openSiteUrl(host: host, loginUrl: loginUrl) }, orElse: { rustOpenSiteUrl(host: host, loginUrl: loginUrl) })
}

// MARK: conversions

func toBlood(_ v: DeviceUses) -> VBMac.DeviceUses {
    VBMac.DeviceUses(
        device: v.device, count: v.count)
}

func toBlood(_ v: Entry) -> VBMac.Entry {
    VBMac.Entry(
        id: v.id, host: v.host, username: v.username, password: v.password, notes: v.notes, quick: v.quick,
        createdAt: v.createdAt, updatedAt: v.updatedAt, deleted: v.deleted, file: v.file.map { toBlood($0) },
        totp: v.totp.map { toBlood($0) }, passkey: v.passkey.map { toBlood($0) }, editOf: v.editOf,
        passwordHistory: v.passwordHistory.map { toBlood($0) }, item: v.item.map { toBlood($0) }, loginUrl: v.loginUrl,
        ownerCode: v.ownerCode, retiredAt: v.retiredAt, secondFactor: v.secondFactor.map { toBlood($0) },
        keepsPassword: v.keepsPassword, changes: v.changes, noteLine: v.noteLine, label: v.label, altHosts: v.altHosts,
        agentChange: v.agentChange)
}

func toBlood(_ v: FileRef) -> VBMac.FileRef {
    VBMac.FileRef(
        label: v.label, name: v.name, mime: v.mime, size: v.size, blob: v.blob, key: v.key, folder: v.folder)
}

func toBlood(_ v: Item) -> VBMac.Item {
    VBMac.Item(
        kind: v.kind, title: v.title, fields: bloodFields(v.fields), folder: v.folder)
}

func toBlood(_ v: Passkey) -> VBMac.Passkey {
    VBMac.Passkey(
        rpId: v.rpId, credentialId: v.credentialId, userHandle: v.userHandle, userName: v.userName,
        userDisplayName: v.userDisplayName, privateKey: v.privateKey, createdAt: v.createdAt)
}

func toBlood(_ v: PasswordStyle) -> VBMac.PasswordStyle {
    VBMac.PasswordStyle(
        words: v.words, digits: v.digits, special: v.special)
}

func toBlood(_ v: PastPassword) -> VBMac.PastPassword {
    VBMac.PastPassword(
        password: v.password, replacedAt: v.replacedAt)
}

func toBlood(_ v: RecentUse) -> VBMac.RecentUse {
    VBMac.RecentUse(
        id: v.id, usedAt: v.usedAt)
}

func toBlood(_ v: SecondFactor) -> VBMac.SecondFactor {
    VBMac.SecondFactor(
        method: v.method, detail: v.detail)
}

func toBlood(_ v: SshIdentity) -> VBMac.SshIdentity {
    VBMac.SshIdentity(
        blob: v.blob, comment: v.comment)
}

func toBlood(_ v: Totp) -> VBMac.Totp {
    VBMac.Totp(
        secret: v.secret, issuer: v.issuer, account: v.account, digits: v.digits, period: v.period,
        algorithm: toBlood(v.algorithm), piece: v.piece, alone: v.alone, fixed: v.fixed)
}

func toBlood(_ v: TotpAlgorithm) -> VBMac.TotpAlgorithm {
    switch v {
    case .sha1: .sha1
    case .sha256: .sha256
    case .sha512: .sha512
    }
}

func toBlood(_ v: UsageRecord) -> VBMac.UsageRecord {
    VBMac.UsageRecord(
        device: v.device, notes: v.notes)
}

func toApp(_ v: VBMac.CodePlacement) -> CodePlacement {
    switch v {
    case .attach(let entryId): .attach(entryId: entryId)
    case .alreadyThere(let entryId): .alreadyThere(entryId: entryId)
    case .newLogin(let site): .newLogin(site: site)
    case .place(let candidates): .place(candidates: candidates)
    }
}

func toApp(_ v: VBMac.CodeSkipReason) -> CodeSkipReason {
    switch v {
    case .counter: .counter
    case .otherKind: .otherKind
    case .unreadable: .unreadable
    }
}

func toApp(_ v: VBMac.DeviceUses) -> DeviceUses {
    DeviceUses(
        device: v.device, count: v.count)
}

func toApp(_ v: VBMac.Entry) -> Entry {
    Entry(
        id: v.id, host: v.host, username: v.username, password: v.password, notes: v.notes, quick: v.quick,
        createdAt: v.createdAt, updatedAt: v.updatedAt, deleted: v.deleted, file: v.file.map { toApp($0) },
        totp: v.totp.map { toApp($0) }, passkey: v.passkey.map { toApp($0) }, editOf: v.editOf,
        passwordHistory: v.passwordHistory.map { toApp($0) }, item: v.item.map { toApp($0) }, loginUrl: v.loginUrl,
        ownerCode: v.ownerCode, retiredAt: v.retiredAt, secondFactor: v.secondFactor.map { toApp($0) },
        keepsPassword: v.keepsPassword, changes: v.changes, noteLine: v.noteLine, label: v.label, altHosts: v.altHosts,
        agentChange: v.agentChange)
}

func toApp(_ v: VBMac.EntryUsage) -> EntryUsage {
    EntryUsage(
        total: v.total, recent: v.recent, lastUsed: v.lastUsed, months: v.months, devices: v.devices.map { toApp($0) })
}

func toApp(_ v: VBMac.FileRef) -> FileRef {
    FileRef(
        label: v.label, name: v.name, mime: v.mime, size: v.size, blob: v.blob, key: v.key, folder: v.folder)
}

func toApp(_ v: VBMac.FormField) -> ItemField {
    ItemField(
        key: v.key, label: v.label, secret: v.secret, multiline: v.multiline, hint: v.hint, choices: v.choices, date: v.date)
}

func toApp(_ v: VBMac.ImportedCodes) -> ImportedCodes {
    ImportedCodes(
        codes: v.codes.map { toApp($0) }, skipped: v.skipped.map { toApp($0) }, batchIndex: v.batchIndex, batchSize: v.batchSize,
        batchId: v.batchId)
}

func toApp(_ v: VBMac.Item) -> Item {
    Item(
        kind: v.kind, title: v.title, fields: appFields(v.fields), folder: v.folder)
}

func toApp(_ v: VBMac.ItemKind) -> ItemKind {
    ItemKind(
        kind: v.kind, name: v.name, plural: v.plural, fields: v.fields.map { toApp($0) }, group: v.group, titled: v.titled,
        types: v.types)
}

func toApp(_ v: VBMac.Passkey) -> Passkey {
    Passkey(
        rpId: v.rpId, credentialId: v.credentialId, userHandle: v.userHandle, userName: v.userName,
        userDisplayName: v.userDisplayName, privateKey: v.privateKey, createdAt: v.createdAt)
}

func toApp(_ v: VBMac.PasswordStyle) -> PasswordStyle {
    PasswordStyle(
        words: v.words, digits: v.digits, special: v.special)
}

func toApp(_ v: VBMac.PastPassword) -> PastPassword {
    PastPassword(
        password: v.password, replacedAt: v.replacedAt)
}

func toApp(_ v: VBMac.PendingPassword) -> PendingPassword {
    switch v {
    case .same: .same
    case .earlier(let until): .earlier(until: until)
    case .older(let changed): .older(changed: changed)
    case .new: .new
    }
}

func toApp(_ v: VBMac.SealedFile) -> SealedFile {
    SealedFile(
        blob: v.blob, blobId: v.blobId, key: v.key)
}

func toApp(_ v: VBMac.SecondFactor) -> SecondFactor {
    SecondFactor(
        method: v.method, detail: v.detail)
}

func toApp(_ v: VBMac.SiteLabels) -> SiteLabels {
    SiteLabels(
        shown: v.shown, name: v.name, key: v.key)
}

func toApp(_ v: VBMac.SkippedCode) -> SkippedCode {
    SkippedCode(
        issuer: v.issuer, account: v.account, reason: toApp(v.reason))
}

func toApp(_ v: VBMac.SshAgentRequest) -> SshAgentRequest {
    switch v {
    case .identities: .identities
    case .sign(let key, let data): .sign(key: key, data: data)
    case .other: .other
    }
}

func toApp(_ v: VBMac.SshRequest) -> SshRequest {
    switch v {
    case .login(let user, let hostKey): .login(user: user, hostKey: hostKey)
    case .signature(let namespace): .signature(namespace: namespace)
    }
}

func toApp(_ v: VBMac.Totp) -> Totp {
    Totp(
        secret: v.secret, issuer: v.issuer, account: v.account, digits: v.digits, period: v.period,
        algorithm: toApp(v.algorithm), piece: v.piece, alone: v.alone, fixed: v.fixed)
}

func toApp(_ v: VBMac.TotpAlgorithm) -> TotpAlgorithm {
    switch v {
    case .sha1: .sha1
    case .sha256: .sha256
    case .sha512: .sha512
    }
}

func toApp(_ v: VBMac.TotpCode) -> TotpCode {
    TotpCode(
        code: v.code, period: v.period, secondsRemaining: v.secondsRemaining)
}
#endif
