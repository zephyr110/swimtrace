import SwiftUI
import MapKit
import CoreLocation
import Contacts
import UIKit

/// 取一次当前位置（游泳馆选择器用）：按需请求授权，拿到或失败后回调一次
@Observable
final class VenueLocator: NSObject, CLLocationManagerDelegate {
    private(set) var coordinate: CLLocationCoordinate2D?
    private(set) var isDenied = false
    /// 定位已有结论（拿到、被拒或失败），选择器等它落定再搜
    private(set) var isResolved = false

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var pending = false
    @ObservationIgnored private var onResult: ((CLLocationCoordinate2D?) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// 取一次位置：已授权直接取，未决定先弹授权
    func requestLocation(completion: ((CLLocationCoordinate2D?) -> Void)? = nil) {
        onResult = completion
        switch manager.authorizationStatus {
        case .notDetermined:
            pending = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            isDenied = true
            finish(nil)
        }
    }

    private func finish(_ coordinate: CLLocationCoordinate2D?) {
        isResolved = true
        let callback = onResult
        onResult = nil
        callback?(coordinate)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            if pending {
                pending = false
                manager.requestLocation()
            }
        case .denied, .restricted:
            pending = false
            isDenied = true
            finish(nil)
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        coordinate = latest.coordinate
        finish(latest.coordinate)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let clError = error as? CLError, clError.code == .denied { isDenied = true }
        finish(nil)
    }
}

/// MapKit 新旧接口适配：iOS 26 起用 location / address，之前退回已弃用的 placemark / CLGeocoder
enum VenueGeocoder {
    static func venue(from item: MKMapItem) -> PoolVenue? {
        if #available(iOS 26.0, *) {
            let coordinate = item.location.coordinate
            guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
            let short = nonEmpty(item.address?.shortAddress)
            let full = nonEmpty(item.address?.fullAddress)
            let name = nonEmpty(item.name) ?? short ?? "未命名游泳馆"
            // 反查把街道门牌当名称时，短地址和名称一样，换完整地址免得卡片重复
            let address: String
            if let short, short != name {
                address = short
            } else if let full, full != name {
                address = full
            } else {
                address = ""
            }
            return PoolVenue(
                name: name,
                address: address,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude
            )
        }
        return legacyVenue(from: item)
    }

    /// 坐标反查场馆（使用当前位置）：优先地点名称；查不到退回“当前位置”
    static func venue(at coordinate: CLLocationCoordinate2D) async -> PoolVenue {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        if #available(iOS 26.0, *) {
            if let request = MKReverseGeocodingRequest(location: location),
               let items = try? await request.mapItems,
               let first = items.first,
               let venue = venue(from: first) {
                return venue
            }
        } else if let venue = await legacyReverseVenue(at: location) {
            return venue
        }
        return PoolVenue(name: "当前位置", latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    @available(iOS, deprecated: 26.0, message: "iOS 18–25 的 MapKit 旧接口，单独标注免得工程里散落弃用警告")
    private static func legacyVenue(from item: MKMapItem) -> PoolVenue? {
        let placemark = item.placemark
        let coordinate = placemark.coordinate
        guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
        return PoolVenue(
            name: item.name ?? nonEmpty(placemark.name) ?? "未命名游泳馆",
            address: nonEmpty(placemark.title) ?? "",
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
    }

    @available(iOS, deprecated: 26.0, message: "iOS 18–25 的 CLGeocoder 旧接口")
    private static func legacyReverseVenue(at location: CLLocation) async -> PoolVenue? {
        guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(location).first else { return nil }
        let address: String
        if let postal = placemark.postalAddress {
            address = CNPostalAddressFormatter.string(from: postal, style: .mailingAddress)
                .replacingOccurrences(of: "\n", with: "")
        } else {
            address = nonEmpty(placemark.thoroughfare) ?? ""
        }
        return PoolVenue(
            name: nonEmpty(placemark.name) ?? nonEmpty(placemark.thoroughfare) ?? "当前位置",
            address: address,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

/// 游泳馆选择器：按名称搜索（偏置到当前位置附近）或直接用当前位置，选中即回填表单
struct PoolVenuePickerView: View {
    @Binding var selection: PoolVenue?

    @Environment(\.dismiss) private var dismiss
    @State private var locator = VenueLocator()
    @State private var query = "游泳馆"
    @State private var results: [PoolVenue] = []
    @State private var isSearching = false
    @State private var searchFailed = false
    @State private var isLocating = false
    @State private var showLocationDenied = false

    /// 关键词或定位状态一变就重搜（拿到定位后补上区域偏置）
    private struct SearchKey: Hashable {
        var query: String
        var located: Bool
        var resolved: Bool
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    currentLocationRow
                }
                .listRowBackground(Theme.card)
                Section("搜索结果") {
                    resultRows
                }
                .listRowBackground(Theme.card)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索游泳馆名称或地址")
            .navigationTitle("选择游泳馆")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                if selection != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("清除") {
                            selection = nil
                            dismiss()
                        }
                    }
                }
            }
            .task(id: SearchKey(query: query, located: locator.coordinate != nil, resolved: locator.isResolved)) {
                await search(query)
            }
            .onAppear {
                // 先拿定位给搜索当区域偏置；未决定授权就在这里弹一次
                if locator.coordinate == nil, !locator.isDenied { locator.requestLocation() }
            }
            .alert("需要定位权限", isPresented: $showLocationDenied) {
                Button("去设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("在系统设置中允许泳迹使用定位，才能把当前位置设为游泳馆。")
            }
        }
    }

    private var currentLocationRow: some View {
        Button {
            useCurrentLocation()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "location.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("使用当前位置")
                    Text("按定位反查你所在的场馆")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if isLocating {
                    ProgressView()
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .disabled(isLocating)
    }

    @ViewBuilder
    private var resultRows: some View {
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text("输入关键词搜索游泳馆")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else if isSearching && results.isEmpty {
            HStack(spacing: 10) {
                ProgressView()
                Text("搜索中…")
                    .foregroundStyle(.secondary)
            }
        } else if searchFailed || results.isEmpty {
            Text("没有找到相关游泳馆，换个关键词试试。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            ForEach(results, id: \.self) { venue in
                resultRow(venue)
            }
        }
    }

    private func resultRow(_ venue: PoolVenue) -> some View {
        Button {
            selection = venue
            dismiss()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(venue.name)
                    if !venue.address.isEmpty {
                        Text(venue.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 8)
                if selection == venue {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
    }

    private func search(_ text: String) async {
        let keyword = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else {
            results = []
            searchFailed = false
            isSearching = false
            return
        }
        // 定位还没结论就先等着，不然无区域偏置的首搜会闪一批不相干的结果
        guard locator.isResolved else {
            isSearching = true
            searchFailed = false
            return
        }
        // 输入停顿再发请求，避免每个字都搜一次
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        isSearching = true
        searchFailed = false
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = keyword
        if let center = locator.coordinate {
            request.region = MKCoordinateRegion(center: center, latitudinalMeters: 40000, longitudinalMeters: 40000)
        }
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard !Task.isCancelled else { return }
            results = response.mapItems.compactMap(VenueGeocoder.venue(from:))
            searchFailed = results.isEmpty
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            searchFailed = true
        }
        isSearching = false
    }

    private func useCurrentLocation() {
        guard !isLocating else { return }
        if let coordinate = locator.coordinate {
            isLocating = true
            Task { await resolveLocation(coordinate) }
            return
        }
        isLocating = true
        locator.requestLocation { coordinate in
            Task { @MainActor in
                guard let coordinate else {
                    isLocating = false
                    if locator.isDenied { showLocationDenied = true }
                    return
                }
                await resolveLocation(coordinate)
            }
        }
    }

    private func resolveLocation(_ coordinate: CLLocationCoordinate2D) async {
        let venue = await VenueGeocoder.venue(at: coordinate)
        isLocating = false
        selection = venue
        dismiss()
    }
}
