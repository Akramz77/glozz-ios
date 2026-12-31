//
//  GlozzTests.swift
//  GlozzTests
//
//  Created by Rork on November 7, 2026.
//

import Foundation
import Testing
@testable import Glozz

/// Each test gets its own empty folder, so nothing touches the app's real Documents.
@MainActor
struct AppStoreTests {
    private func emptyFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "glozz-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func status(_ store: AppStore, _ id: String) -> BookingStatus? { store.booking(id)?.status }

    // MARK: Saved state

    @Test func savedStateSurvivesRelaunch() throws {
        let folder = try emptyFolder()
        AppStore(directory: folder).accept("b-req-1")
        #expect(status(AppStore(directory: folder), "b-req-1") == .accepted)
    }

    /// A state file the app cannot read must be kept aside, never overwritten by demo data.
    @Test func unreadableStateIsKeptAside() throws {
        let folder = try emptyFolder()
        let saved = Data(#"{"role":"client","bookings":"format inconnu"}"#.utf8)
        try saved.write(to: folder.appending(path: "glozz-state-v2.json"))

        _ = AppStore(directory: folder)

        let copies = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("glozz-state-v2.illisible") }
        #expect(copies.count == 1)
        #expect(try copies.first.map { try Data(contentsOf: $0) } == saved)
    }

    @Test func unreadableGrowthIsKeptAside() throws {
        let folder = try emptyFolder()
        let saved = Data("pas du json".utf8)
        try saved.write(to: folder.appending(path: "glozz-growth-v1.json"))

        _ = AppStore(directory: folder)

        let copies = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("glozz-growth-v1.illisible") }
        #expect(copies.count == 1)
        #expect(try copies.first.map { try Data(contentsOf: $0) } == saved)
    }

    // MARK: Rating

    @Test func firstRatingAddsOneReview() throws {
        let store = AppStore(directory: try emptyFolder())
        store.validate("b-sofia-3")
        let proID = try #require(store.booking("b-sofia-3")?.proID)
        let before = try #require(store.pro(proID)?.reviewCount)

        store.rate("b-sofia-3", stars: 4, review: "", tip: 0)

        #expect(store.pro(proID)?.reviewCount == before + 1)
        #expect(store.booking("b-sofia-3")?.rating == 4)
    }

    /// "b-sofia-1" is already rated 5 in the demo data: rating it again replaces the old note.
    @Test func ratingAgainReplacesTheOldNote() throws {
        let store = AppStore(directory: try emptyFolder())
        let proID = try #require(store.booking("b-sofia-1")?.proID)
        let pro = try #require(store.pro(proID))
        let expected = ((pro.rating * Double(pro.reviewCount) - 5 + 1) / Double(pro.reviewCount) * 10).rounded() / 10

        store.rate("b-sofia-1", stars: 1, review: "", tip: 0)

        #expect(store.pro(proID)?.reviewCount == pro.reviewCount)
        #expect(store.pro(proID)?.rating == expected)
        #expect(store.booking("b-sofia-1")?.rating == 1)
    }

    @Test func unfinishedBookingCannotBeRated() throws {
        let store = AppStore(directory: try emptyFolder())
        let proID = try #require(store.booking("b-sofia-2")?.proID)
        let before = store.pro(proID)?.reviewCount

        store.rate("b-sofia-2", stars: 1, review: "", tip: 0)

        #expect(store.booking("b-sofia-2")?.rating == nil)
        #expect(store.pro(proID)?.reviewCount == before)
    }

    // MARK: Status changes

    /// "b-sofia-1" is done and paid: no action may reopen or cancel it.
    @Test func finishedBookingStaysFinished() throws {
        let store = AppStore(directory: try emptyFolder())
        store.cancel("b-sofia-1")
        store.proCancel("b-sofia-1")
        store.refuse("b-sofia-1")
        store.accept("b-sofia-1")
        store.setEnRoute("b-sofia-1")
        store.setArrived("b-sofia-1")
        store.markNoShow("b-sofia-1")
        #expect(status(store, "b-sofia-1") == .done)
        #expect(store.booking("b-sofia-1")?.noShow != true)
    }

    @Test func confirmedBookingCannotBeRefusedOrAcceptedAgain() throws {
        let store = AppStore(directory: try emptyFolder())
        store.refuse("b-sofia-2")
        #expect(status(store, "b-sofia-2") == .accepted)

        store.setEnRoute("b-sofia-2")
        store.accept("b-sofia-2")
        #expect(status(store, "b-sofia-2") == .enRoute)
    }

    @Test func pendingRequestCannotSkipAcceptance() throws {
        let store = AppStore(directory: try emptyFolder())
        store.setEnRoute("b-req-1")
        store.setArrived("b-req-1")
        store.markNoShow("b-req-1")
        store.addPhotos("b-req-1", before: ["demo-before"], after: ["demo-after"])
        store.start("b-req-1")
        store.finish("b-req-1")
        #expect(status(store, "b-req-1") == .pending)
    }

    @Test func serviceAwaitingValidationCannotBeCancelled() throws {
        let store = AppStore(directory: try emptyFolder())
        store.cancel("b-sofia-3")
        store.proCancel("b-sofia-3")
        #expect(status(store, "b-sofia-3") == .awaitingValidation)
    }

    /// The normal mission path still works from request to payment.
    @Test func missionRunsFromRequestToDone() throws {
        let store = AppStore(directory: try emptyFolder())
        store.accept("b-req-1")
        #expect(status(store, "b-req-1") == .accepted)
        store.setEnRoute("b-req-1")
        #expect(status(store, "b-req-1") == .enRoute)
        store.setArrived("b-req-1")
        #expect(status(store, "b-req-1") == .arrived)
        store.addPhotos("b-req-1", before: ["demo-before"])
        store.start("b-req-1")
        #expect(status(store, "b-req-1") == .inProgress)
        store.addPhotos("b-req-1", after: ["demo-after"])
        store.finish("b-req-1")
        #expect(status(store, "b-req-1") == .awaitingValidation)
        store.validate("b-req-1")
        #expect(status(store, "b-req-1") == .done)
    }

    @Test func clientAndProCanStillCancelBeforeTheStart() throws {
        let store = AppStore(directory: try emptyFolder())
        store.cancel("b-sofia-2")
        #expect(status(store, "b-sofia-2") == .cancelled)
        store.refuse("b-req-1")
        #expect(status(store, "b-req-1") == .cancelled)
        store.accept("b-req-2")
        store.proCancel("b-req-2")
        #expect(status(store, "b-req-2") == .cancelled)
    }
}
