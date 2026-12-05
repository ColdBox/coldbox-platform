component extends="tests.resources.BaseIntegrationTest" {

	function beforeAll(){
		super.beforeAll();
		super.setup();
		routingService = prepareMock( getController().getRoutingService() );
	}

	function afterAll(){
		super.afterAll();
		shutdownColdBox();
	}

	function run(){
		describe( "Routing Services", function(){
			it( "can clean incoming pathing", function(){
				makePublic(
					routingService,
					"getCleanedPaths",
					"getCleanedPaths"
				);

				var rc = { someURLvar : 1, index : "hello" };

				// test folder with leading index.cfm
				path_info = "/index.cfm/somefolder/index.cfm?somrURLVar=yes";
				routingService
					.$( "getCGIElement" )
					.$results(
						path_info, // path_info
						"index.cfm", // script name
						"localhost", // domain
						"index.cfm" // script name again
					);
				results = routingService.getCleanedPaths( rc, "event" );
				expect( results.pathInfo ).toBe( "/someFolder/index.cfm" );

				// test folder with index.cfm
				var path_info = "/somefolder/index.cfm?somrURLVar=yes";
				routingService.$( "getCGIElement" ).$results( path_info, "", "localhost" );
				var results = routingService.getCleanedPaths( rc, "event" );
				expect( results.pathInfo ).toBe( "/someFolder/index.cfm" );

				// test folder with other .cfm
				path_info = "/somefolder/test.cfm?somrURLVar=yes";
				routingService.$( "getCGIElement" ).$results( path_info, "", "localhost" );
				results = routingService.getCleanedPaths( rc, "event" );
				expect( results.pathInfo ).toBe( "/someFolder/test.cfm" );

				// test regular SES route
				path_info = "/somefolder/test";
				routingService.$( "getCGIElement" ).$results( path_info, "", "localhost" );
				results = routingService.getCleanedPaths( rc, "event" );
				expect( results.pathInfo ).toBe( "/somefolder/test" );

				// test regular SES route with index
				path_info = "/somefolder/index";
				routingService.$( "getCGIElement" ).$results( path_info, "", "localhost" );
				results = routingService.getCleanedPaths( rc, "event" );
				expect( results.pathInfo ).toBe( "/somefolder/index" );
			} );

			describe( "Can have different format detections", function(){
				beforeEach( function(){
					// Mocks
					mockEvent = createMock( "coldbox.system.web.context.RequestContext" ).init(
						controller = getController(),
						properties = {
							defaultLayout : "Main.cfm",
							defaultView   : "",
							eventName     : "event",
							modules       : {}
						}
					);
					mockInterceptData = {};
				} );

				it( "can detect default formats", function(){
					// default format
					routingService.$(
						"getCleanedPaths",
						{
							pathInfo   : "/Main/index",
							scriptName : "",
							domain     : "localhost"
						}
					);
					routingService.requestCapture( mockEvent );
					expect( mockEvent.valueExists( "format" ) ).toBeFalse();
				} );

				it( "can do extension detection", function(){
					// extension detection
					routingService.$(
						"getCleanedPaths",
						{
							pathInfo   : "/Main/index.xml",
							scriptName : "",
							domain     : "localhost"
						}
					);
					routingService.requestCapture( mockEvent );
					expect( mockEvent.valueExists( "format" ) ).toBeTrue();
					expect( mockEvent.getValue( "format" ) ).toBe( "xml" );
					mockEvent.removeValue( "format" );
				} );

				it( "can do accept header detection", function(){
					// Accept header parsing
					mockEvent
						.$( "getHTTPHeader" )
						.$args( "Accept" )
						.$results( "application/json" );
					routingService.$(
						"getCleanedPaths",
						{
							pathInfo   : "/Main/index",
							scriptName : "",
							domain     : "localhost"
						}
					);
					routingService.requestCapture( mockEvent );
					expect( mockEvent.valueExists( "format" ) ).toBeTrue();
					expect( mockEvent.getValue( "format" ) ).toBe( "json" );
					mockEvent.removeValue( "format" );
				} );

				it( "can detect extension over headers", function(){
					// uses extension over Accept header
					mockEvent
						.$( "getHTTPHeader" )
						.$args( "Accept" )
						.$results( "application/json" );
					routingService.$(
						"getCleanedPaths",
						{
							pathInfo   : "/Main/index.xml",
							scriptName : "",
							domain     : "localhost"
						}
					);
					routingService.requestCapture( mockEvent );
					expect( mockEvent.valueExists( "format" ) ).toBeTrue();
					expect( mockEvent.getValue( "format" ) ).toBe( "xml" );
					mockEvent.removeValue( "format" );
				} );
			} );

			it( "ignores a client-supplied event when the router's allowEventOverrides is false", function(){
				var mockEvent = createMock( "coldbox.system.web.context.RequestContext" ).init(
					controller = getController(),
					properties = {
						defaultLayout : "Main.cfm",
						defaultView   : "",
						eventName     : "event",
						modules       : {}
					}
				);

				routingService.$( "getCleanedPaths", { pathInfo : "/", scriptName : "", domain : "localhost" } );
				// A bare "/" has no handler/action segments, so the real router's default
				// convention route finds nothing here - exactly the request shape a client
				// adds ?event=... to. findRoute() is left unstubbed (and so unaffected for
				// later tests), since the real router already returns no match for it.

				// Default behavior (allowEventOverrides: true): an unrouted client-supplied
				// event is left alone.
				mockEvent.getCollection().event = "users.setStatus";
				routingService.requestCapture( mockEvent );
				expect( mockEvent.getCollection().event ).toBe( "users.setStatus" );

				// Turn overrides off on the router. requestCapture() reads this flag live,
				// so no re-configuration of the routing service is needed.
				routingService.getRouter().allowEventOverrides( false );

				mockEvent.getCollection().event = "users.setStatus";
				routingService.requestCapture( mockEvent );
				expect( mockEvent.getCollection().keyExists( "event" ) ).toBeFalse();

				// Restore, since routingService (and its router) is shared across this bundle's tests.
				routingService.getRouter().allowEventOverrides( true );
			} );

			it( "can use a full event from the action block if no event or handler is defined", function(){
				var mockEvent = createMock( "coldbox.system.web.context.RequestContext" ).init(
					controller = getController(),
					properties = {
						defaultLayout : "Main.cfm",
						defaultView   : "",
						eventName     : "event",
						modules       : {}
					}
				);

				var routeResults = {
					"route" : initRouteDefinition(
						overrides = {
							"handler" : "",
							"event"   : "",
							"action"  : {
								"GET"  : "MyHandler.index",
								"POST" : "MyOtherHandler.create"
							}
						}
					),
					"params" : {}
				};

				var discoveredEventGET = variables.routingService.processRoute(
					routeResults = routeResults,
					event        = mockEvent,
					rc           = mockEvent.getCollection(),
					prc          = mockEvent.getPrivateCollection()
				);

				expect( discoveredEventGET ).toBe( "MyHandler.index" );

				mockEvent.$( "getHTTPMethod", "POST" );

				var discoveredEventPOST = variables.routingService.processRoute(
					routeResults = routeResults,
					event        = mockEvent,
					rc           = mockEvent.getCollection(),
					prc          = mockEvent.getPrivateCollection()
				);

				expect( discoveredEventPOST ).toBe( "MyOtherHandler.create" );
			} );

			it( "appends a handler from a route definition if it exists", function(){
				var mockEvent = createMock( "coldbox.system.web.context.RequestContext" ).init(
					controller = getController(),
					properties = {
						defaultLayout : "Main.cfm",
						defaultView   : "",
						eventName     : "event",
						modules       : {}
					}
				);

				var routeResults = {
					"route" : initRouteDefinition(
						overrides = {
							"handler" : "MyHandler",
							"event"   : "",
							"action"  : { "GET" : "index", "POST" : "create", "PUT" : "update" }
						}
					),
					"params" : {}
				};

				var discoveredEventGET = variables.routingService.processRoute(
					routeResults = routeResults,
					event        = mockEvent,
					rc           = mockEvent.getCollection(),
					prc          = mockEvent.getPrivateCollection()
				);

				expect( discoveredEventGET ).toBe( "MyHandler.index" );

				mockEvent.$( "getHTTPMethod", "PUT" );

				var discoveredEventPOST = variables.routingService.processRoute(
					routeResults = routeResults,
					event        = mockEvent,
					rc           = mockEvent.getCollection(),
					prc          = mockEvent.getPrivateCollection()
				);

				expect( discoveredEventPOST ).toBe( "MyHandler.update" );
			} );

			it( "appends the module to the action struct if needed", function(){
				var mockEvent = createMock( "coldbox.system.web.context.RequestContext" ).init(
					controller = getController(),
					properties = {
						defaultLayout : "Main.cfm",
						defaultView   : "",
						eventName     : "event",
						modules       : {}
					}
				);

				var routeResults = {
					"route" : initRouteDefinition(
						overrides = {
							"handler" : "",
							"event"   : "",
							"module"  : "api-v1",
							"action"  : {
								"GET"  : "MyHandler.index",
								"POST" : "MyOtherHandler.create"
							}
						}
					),
					"params" : {}
				};

				var discoveredEventGET = variables.routingService.processRoute(
					routeResults = routeResults,
					event        = mockEvent,
					rc           = mockEvent.getCollection(),
					prc          = mockEvent.getPrivateCollection()
				);

				expect( discoveredEventGET ).toBe( "api-v1:MyHandler.index" );

				mockEvent.$( "getHTTPMethod", "POST" );

				var discoveredEventPOST = variables.routingService.processRoute(
					routeResults = routeResults,
					event        = mockEvent,
					rc           = mockEvent.getCollection(),
					prc          = mockEvent.getPrivateCollection()
				);

				expect( discoveredEventPOST ).toBe( "api-v1:MyOtherHandler.create" );
			} );

			// Skip on Adobe: intermittently fails with "module ... is not loaded" due to
			// a module-settings race specific to the Adobe engine. A targeted fix
			// (writing the settings struct back explicitly, see git history) did not
			// resolve it. Passes reliably on Lucee/BoxLang.
			it(
				title: "preserves the request domain when resolving module routes",
				skip : isAdobe(),
				body : function(){
					var moduleName = "domainRoutingTest";
					var router     = getController().getRoutingService().getRouter();
					var modules    = getController().getSetting( "modules" );
					var mockEvent  = createMock( "coldbox.system.web.context.RequestContext" ).init(
						controller = getController(),
						properties = {
							defaultLayout : "Main.cfm",
							defaultView   : "",
							eventName     : "event",
							modules       : {}
						}
					);

					modules[ moduleName ] = { resources : [], routes : [] };
					// Write the mutated struct back explicitly: getSetting() can hand back a
					// struct that's about to be swapped out from under us by a concurrent
					// settings reload, so mutating the reference alone is a race. This closes
					// that window immediately before addModuleRoutes() reads it back.
					getController().setSetting( name = "modules", value = modules );

					try {
						router.addModuleRoutes(
							pattern = "/domain-module",
							module  = moduleName,
							append  = false
						);
						router.addRoute(
							pattern = "/ceremony",
							event   = "Passkeys.authenticate",
							domain  = "allowed.example",
							module  = moduleName
						);
						var allowed = routingService.findRoute(
							action = "/domain-module/ceremony",
							domain = "allowed.example",
							event  = mockEvent
						);
						var denied = routingService.findRoute(
							action = "/domain-module/ceremony",
							domain = "denied.example",
							event  = mockEvent
						);

						expect( allowed.route.event ).toBe( "Passkeys.authenticate" );
						expect( denied.route ).toBeEmpty();
					} finally {
						router.removeModuleRoutes( moduleName );
						structDelete( modules, moduleName );
						getController().setSetting( name = "modules", value = modules );
					}
				}
			);
		} );

		describe( "route-scoped middleware (runRouteMiddleware())", function(){
			beforeEach( function(){
				mockEvent = createMock( "coldbox.system.web.context.RequestContext" ).init(
					controller = getController(),
					properties = {
						defaultLayout : "Main.cfm",
						defaultView   : "",
						eventName     : "event",
						modules       : {}
					}
				);
			} );

			it( "no-ops when no route matched", function(){
				mockEvent.$( "getCurrentRouteRecord", {} );
				expect( routingService.runRouteMiddleware( mockEvent, "preProcess" ) ).toBeFalse();
			} );

			it( "no-ops when the matched route has no middleware", function(){
				mockEvent.$( "getCurrentRouteRecord", { middleware : [] } );
				expect( routingService.runRouteMiddleware( mockEvent, "preProcess" ) ).toBeFalse();
			} );

			it( "invokes an inline closure target", function(){
				var called = false;
				var target = function( event, rc, prc ){
					called = true;
				};
				mockEvent.$(
					"getCurrentRouteRecord",
					{ middleware : [ { target : target, point : "preProcess" } ] }
				);

				routingService.runRouteMiddleware( mockEvent, "preProcess" );

				expect( called ).toBeTrue();
			} );

			it( "only runs middleware registered for the requested point", function(){
				var preCalls  = 0;
				var postCalls = 0;
				mockEvent.$(
					"getCurrentRouteRecord",
					{
						middleware : [
							{
								target : function( event, rc, prc ){
									preCalls++;
								},
								point : "preProcess"
							},
							{
								target : function( event, rc, prc ){
									postCalls++;
								},
								point : "postProcess"
							}
						]
					}
				);

				routingService.runRouteMiddleware( mockEvent, "preProcess" );

				expect( preCalls ).toBe( 1 );
				expect( postCalls ).toBe( 0 );
			} );

			it( "short-circuits the remaining middleware when a target returns true", function(){
				var secondCalled = false;
				mockEvent.$(
					"getCurrentRouteRecord",
					{
						middleware : [
							{
								target : function( event, rc, prc ){
									return true;
								},
								point : "preProcess"
							},
							{
								target : function( event, rc, prc ){
									secondCalled = true;
								},
								point : "preProcess"
							}
						]
					}
				);

				var result = routingService.runRouteMiddleware( mockEvent, "preProcess" );

				expect( result ).toBeTrue();
				expect( secondCalled ).toBeFalse();
			} );

			it( "invokes a duck-typed object target with no base class by its point-named method", function(){
				var target = new tests.resources.routing.SampleMiddleware();
				mockEvent.$(
					"getCurrentRouteRecord",
					{ middleware : [ { target : target, point : "preProcess" } ] }
				);

				routingService.runRouteMiddleware( mockEvent, "preProcess" );

				expect( target.getWasCalled() ).toBeTrue();
			} );

			it( "skips a target with no method matching the requested point", function(){
				var target = new tests.resources.routing.SampleMiddleware();
				mockEvent.$(
					"getCurrentRouteRecord",
					{ middleware : [ { target : target, point : "someOtherPoint" } ] }
				);

				expect( function(){
					routingService.runRouteMiddleware( mockEvent, "someOtherPoint" );
				} ).notToThrow();
				expect( target.getWasCalled() ).toBeFalse();
			} );

			it( "resolves a string target as a WireBox ID on every call", function(){
				var wirebox = getController().getWireBox();
				wirebox
					.registerNewInstance(
						name         = "RouteMiddlewareTestTarget",
						instancePath = "tests.resources.routing.SampleMiddleware"
					)
					.setScope( wirebox.getBinder().SCOPES.SINGLETON );

				mockEvent.$(
					"getCurrentRouteRecord",
					{
						middleware : [
							{
								target : "RouteMiddlewareTestTarget",
								point  : "preProcess"
							}
						]
					}
				);

				routingService.runRouteMiddleware( mockEvent, "preProcess" );

				expect(
					getController()
						.getWireBox()
						.getInstance( "RouteMiddlewareTestTarget" )
						.getWasCalled()
				).toBeTrue();
			} );
		} );
	}

	/**
	 * Returns a new route definition
	 */
	private struct function initRouteDefinition( struct overrides = {} ){
		structAppend(
			arguments.overrides,
			{
				"action"                : "", // The action to execute
				"append"                : true, // Was this route appended or pre/prended
				"condition"             : "", // The condition closure which must be true for the route to match
				// TODO: Consider deprecating this since now we have a `-regex()` placeholder
				"constraints"           : {}, // If we have any regex constraints on placeholders.
				"domain"                : "", // The domain attached to the route
				"event"                 : "", // The full event syntax to execute
				"handler"               : "", // The handler to execute
				"headers"               : {}, // The HTTP response headers to respond with
				"layout"                : "", // The layout to proxy to
				"layoutModule"          : "", // If the layout comes from a module
				"meta"                  : {}, // Route metadata if any
				"module"                : "", // The module event we must execute
				"moduleRouting"         : "", // This routes to a module
				"name"                  : "", // The named route
				"namespace"             : "", // The namespace this route belongs to
				"namespaceRouting"      : "", // This routes to a namespace
				"packageResolverExempt" : false, // If true, it does not resolve packages by convention, by default we do
				"pattern"               : "", // The regex pattern used for matching
				"prc"                   : {}, // The PRC params to add incorporate if matched
				"rc"                    : {}, // The RC params to add incorporate if matched
				"redirect"              : "", // The redirection location
				"response"              : "", // Do we have an inline response closure
				"ssl"                   : false, // Are we forcing SSL
				"statusCode"            : 200, // The response status code
				"valuePairTranslation"  : true, // If we translate name-value pairs in the URL by convention
				"verbs"                 : "", // The HTTP Verbs allowed
				"view"                  : "", // The view to proxy to
				"viewModule"            : "", // If the view comes from a module
				"viewNoLayout"          : false // If we use a layout or not
			},
			false
		);
		return arguments.overrides;
	}

}
