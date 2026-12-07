import Foundation
import Testing
@testable import QuadUI

/// Back/Forward bookkeeping: visits, steps, skipping what can't be shown, and the cap.
struct NavigationHistoryTests {
	let a = NavigationLocation(selection: .session("a"), projectIDs: nil, showsBoard: false)
	let b = NavigationLocation(selection: .session("b"), projectIDs: ["p"], showsBoard: false)
	let c = NavigationLocation(selection: nil, projectIDs: nil, showsBoard: true)
	let all: (NavigationLocation) -> Bool = { _ in true }

	private func history(_ locations: NavigationLocation...) -> NavigationHistory {
		var history = NavigationHistory()
		locations.forEach { history.visit($0) }
		return history
	}

	@Test func emptyHistoryGoesNowhere() {
		var history = NavigationHistory()
		#expect(history.current == nil)
		#expect(!history.canGoBack(where: all) && !history.canGoForward(where: all))
		#expect(history.back(where: all) == nil)
		#expect(history.forward(where: all) == nil)
	}

	@Test func backAndForwardMoveWithoutAddingEntries() {
		var history = history(a, b, c)
		#expect(history.back(where: all) == b)
		#expect(history.back(where: all) == a)
		#expect(!history.canGoBack(where: all))
		#expect(history.forward(where: all) == b)
		#expect(history.current == b)
		#expect(history.entries == [a, b, c])
	}

	@Test func visitingTheCurrentLocationAddsNothing() {
		var history = history(a, b)
		history.visit(b)
		#expect(history.entries == [a, b])
		_ = history.back(where: all)
		history.visit(a)
		#expect(history.entries == [a, b])
		#expect(history.canGoForward(where: all))
	}

	@Test func visitingAfterGoingBackDropsTheForwardEntries() {
		var history = history(a, b, c)
		_ = history.back(where: all)
		_ = history.back(where: all)
		history.visit(c)
		#expect(history.entries == [a, c])
		#expect(!history.canGoForward(where: all))
	}

	@Test func stepsSkipWhatCantBeShownOrIsAlreadyShowing() {
		var history = history(a, b, a, c)
		let notB: (NavigationLocation) -> Bool = { $0 != b }
		#expect(history.back(where: notB) == a)
		#expect(history.index == 2)
		#expect(!history.canGoBack(where: notB))
		#expect(history.canGoForward(where: notB))
		#expect(!history.canGoForward(where: { $0 != c }))
		#expect(history.forward(where: { $0 != c }) == nil)
		#expect(history.index == 2)
	}

	@Test func replacingTheCurrentEntryKeepsOneEntry() {
		var history = NavigationHistory()
		history.replaceCurrent(with: c)
		#expect(history.entries == [c])
		history.replaceCurrent(with: a)
		#expect(history.entries == [a])
		history.visit(b)
		_ = history.back(where: all)
		history.replaceCurrent(with: c)
		#expect(history.entries == [c])
	}

	@Test func keepsTheNewestHundred() {
		var history = NavigationHistory()
		for index in 0..<(NavigationHistory.limit + 20) { history.visit(NavigationLocation(selection: .session("\(index)"), projectIDs: nil, showsBoard: false)) }
		#expect(history.entries.count == NavigationHistory.limit)
		#expect(history.entries.first?.selection == .session("20"))
		#expect(history.current?.selection == .session("\(NavigationHistory.limit + 19)"))
		#expect(history.back(where: all)?.selection == .session("\(NavigationHistory.limit + 18)"))
	}
}
