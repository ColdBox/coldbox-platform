# Changelog

All notable changes to this project will be documented here: <https://coldbox.ortusbooks.com/intro/release-history> and summarized in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

* * *

## [Unreleased]

### Added

- `Router.allowEventOverrides( false )` stops a client-supplied `url.event`/`form.event` from selecting the event to run when no route matches the request. It defaults to `true`, ColdBox's historical behavior, so upgrading changes nothing. Set it to `false` once your routes cover every URL you intend to serve, and an unrouted `?event=`/`event` field is ignored instead of executed, closing off direct, unrouted `handler.action` execution as an attack surface.

### Fixed

- `COLDBOX-1494` `ScheduledExecutor.schedule()` ignored the `loadAppContext` argument and always used the executor's value. It now accepts the argument and defaults to the executor's value. The console and file appenders use it to start their log listener without loading the application context, which could be slow on Adobe ColdFusion and block other requests that were logging. Other appenders still load it: a custom appender that does not need the application can set `variables.loadAppContext = false`.
- `COLDBOX-1491` `onFirstBusinessDayOfTheMonth()` ran on the first Monday of the month instead of the first weekday. `DateTimeHelper.getFirstBusinessDayOfTheMonth()` now returns the 1st for months starting Monday to Friday, and the following Monday when the 1st is a Saturday or Sunday.
- `COLDBOX-1468` The `toAi()` routes (`/invoke`, `/stream`, `/batch`) answered HTTP 500 when the request had no body or the body was not a JSON object. They now answer 400 with `{ "error": true, "message": "The request body must be a JSON object" }` for a missing body, invalid JSON, a JSON array or a JSON string.
- `COLDBOX-1466` Event caching ignored `noExecution()`. When an interceptor, route middleware or the request start handler denied a request (for example `renderData( statusCode = 429 ).noExecution()`), a warm cached event was still served with its cached 200, and a denied response for a cold event was cached and then served to allowed requests. Denied requests now skip event cache delivery and are never cached.
- The development error page (`BugReport.cfm`) failed with an `encodeForHTML` error when an exception's `extendedInfo` was a struct, as BoxLang modules such as bx-orm set it, and hid the real error. `ExceptionBean.getExtendedInfo()` now always returns a string: complex values come back as JSON.

### Removed

- Lucee 5 is no longer supported or tested. The minimum Lucee version is now Lucee 6.

## [8.3.0] - 2026-10-13

### Added

- Browser testing for ColdBox applications (BoxLang), built on TestBox browser support and bx-playwright: annotate any `BaseTestCase` with `@browser`, `@browserProfile` or `@baseURL` and it gets TestBox's `browse()`, `this.playwright()`, `browserAvailable()` and browser matchers, while it still loads your application like any integration test. `BaseTestCase` adds the ColdBox helpers `routeURL()`, `visitRoute()` and `assertRouteIs()` for named routes, including module routes. Logged-in tests use bx-playwright saved sessions. Needs a TestBox release with annotation-driven browser support (Ortus-Solutions/TestBox#222). The route helpers build paths from the web root: the `appMapping` is not part of them, set `webMapping` when the app is served from a sub folder. With params, a route with optional placeholders resolves to the longest variant the params fill. They throw `BaseTestCase.NoColdBoxApp` when no ColdBox application is loaded.
- `group()` now accepts a `meta` struct option that every route inside the group inherits. Nested groups merge outer-first and a route's own `meta()` values win on conflict. This lets a single group declare route metadata, for example the permissions consumed by security middleware.
- `Router.registerMiddleware()` registers a closure, lambda, object instance or WireBox ID under a name, singly or as a struct of `name : target` pairs, so it can be referenced from `middleware()`, `group( { middleware : [ name ] } )` and `withoutMiddleware( name )`. Registering a name that already exists, including a `middlewareGroup()` name, throws `Router.DuplicateMiddleware` unless `force = true`. (COLDBOX-1460)

### Fixed

- `event.route( "name@module" )` built module route links without a slash between the module entry point and the route pattern
- Adobe ColdFusion: a request context decorator copied the `this` reference of the original context, so its inherited methods ran against the original context and missed the decorator's own state and mocks
- `COLDBOX-1456` `Bootstrap.onSessionStart()` ran the session start handler on a controller that was still loading during a reinit. It now skips the event until the controller is initiated.
- WireBox released a circular partner to other threads before the outer object finished wiring. A singleton, engine scope or CacheBox object built inside another build left the wiring set as soon as its own wiring ended, while holding a reference to the outer object. Keys now stay marked until the outermost build completes, tracked on the injector across all scopes.
- `COLDBOX-1455` WireBox singleton, engine (application, session, server) and CacheBox scopes handed objects to other threads before their dependencies were wired. A single wiring lock now makes other threads wait, while the wiring thread still resolves circular dependencies.
- `BaseTestCase.execute()` (and the `get()`, `post()`, etc. helpers built on it) now runs route-scoped middleware registered with `Router.middleware()`, in the same order as the Bootstrap, so integration tests exercise the same request lifecycle as a real request.
- Passing a component instance as route middleware (for example `middleware( myObject )`) no longer fails on engines where `isStruct()` is true for components. (COLDBOX-1460)

### Changed

- WireBox `CFScopes` scope renamed to `EngineScopes`

## [8.2.0] - 2026-09-23

- <https://coldbox.ortusbooks.com/readme/release-history/whats-new-with-8.2.0>

## [8.1.0] - 2026-04-14

- <https://coldbox.ortusbooks.com/readme/release-history/whats-new-with-8.1.0>

## [8.0.5] - 2025-11-07

### Fixed

- ColdBoxProxy typo on getting page context length

## [8.0.4] - 2025-11-06

### Fixed

- add dependency install so dependencies can be built correctly

## [8.0.3] - 2025-11-05

### Fixed

- Left extra debugging info in the router.

## [8.0.2] - 2025-11-05

### Fixed

- Router not being detected in `boxlang` and `modern` layouts

## [8.0.1] - 2025-10-28

### Fixed

- Update bx-coldbox location as it was pointing to the wrong place.

## [8.0.0] - 2025-10-10

- <https://coldbox.ortusbooks.com/readme/release-history/whats-new-with-8.0.0>
- <https://coldbox.ortusbooks.com/readme/upgrading-to-coldbox-8>

[unreleased]: https://github.com/ColdBox/coldbox-platform/compare/v8.3.0...HEAD
[8.3.0]: https://github.com/ColdBox/coldbox-platform/compare/v8.2.0...v8.3.0
[8.2.0]: https://github.com/ColdBox/coldbox-platform/compare/v8.1.0...v8.2.0
[8.1.0]: https://github.com/ColdBox/coldbox-platform/compare/v8.0.5...v8.1.0
[8.0.5]: https://github.com/ColdBox/coldbox-platform/compare/v8.0.4...v8.0.5
[8.0.4]: https://github.com/ColdBox/coldbox-platform/compare/v8.0.3...v8.0.4
[8.0.3]: https://github.com/ColdBox/coldbox-platform/compare/v8.0.2...v8.0.3
[8.0.2]: https://github.com/ColdBox/coldbox-platform/compare/v8.0.1...v8.0.2
[8.0.1]: https://github.com/ColdBox/coldbox-platform/compare/v8.0.0...v8.0.1
[8.0.0]: https://github.com/ColdBox/coldbox-platform/compare/2782f650918c6a2399f48a8ceb8b749177f47beb...v8.0.0
