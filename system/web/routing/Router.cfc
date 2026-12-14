/**
 * Copyright Since 2005 ColdBox Framework by Luis Majano and Ortus Solutions, Corp
 * www.ortussolutions.com
 * ---
 * Manages all the routing definitions for the application and exposes the ColdBox Routing DSL
 */
component
	threadsafe
	serializable="false"
	accessors   ="true"
	delegates   ="Async@coreDelegates,
				Interceptor@cbDelegates,
				Settings@cbDelegates,
				Flow@coreDelegates,
				Env@coreDelegates,
				Population@cbDelegates,
				Rendering@cbDelegates"
{

	/****************************************************************
	 * DI *
	 ****************************************************************/

	property
		name    ="cachebox"
		inject  ="cachebox"
		delegate="getCache";

	property
		name    ="controller"
		inject  ="coldbox"
		delegate="relocate,runEvent,runRoute";

	property name="flash" inject="coldbox:flash";

	property name="logBox" inject="logbox";

	property name="log" inject="logbox:logger:{this}";

	property
		name    ="wirebox"
		inject  ="wirebox"
		delegate="getInstance";

	/****************************************************************
	 * Properties *
	 ****************************************************************/

	/**
	 * The routing table
	 */
	property name="routes" type="array";

	/**
	 * Modules Routing Table
	 */
	property name="moduleRoutingTable" type="struct";

	/**
	 * Namespace routing tables
	 */
	property name="namespaceRoutingTable" type="struct";

	/**
	 * Flag to enable/disable routing
	 */
	property
		name   ="enabled"
		type   ="boolean"
		default="true";

	/**
	 * Loose matching flag for regex matches
	 */
	property
		name   ="looseMatching"
		type   ="boolean"
		default="false";

	/**
	 * Detect extensions flag, so it can place a 'format' variable on the rc
	 */
	property
		name   ="extensionDetection"
		type   ="boolean"
		default="true";

	/**
	 * Throw an exception when extension detection is invalid or not
	 */
	property
		name   ="throwOnInvalidExtension"
		type   ="boolean"
		default="false";

	/**
	 * Initialize the valid extensions to detect
	 */
	property
		name   ="validExtensions"
		type   ="string"
		default="json,jsont,xml,cfm,cfml,html,htm,rss,pdf";

	/**
	 * Base routing URL
	 */
	property name="baseURL" type="string";

	/**
	 * This flag denotes that the routing service will discover the incoming base URL from the host + ssl + environment.
	 * If off, then it will use whatever the base URL was set in the router.
	 */
	property
		name   ="multiDomainDiscovery"
		type   ="boolean"
		default="true";

	/**
	 * Fluent route construct
	 */
	property name="thisRoute" type="struct";

	/**
	 * Fluent route construct for modules
	 */
	property name="thisModule" type="string";

	/**
	 * Fluent route construct for with routing
	 */
	property name="withClosure" type="struct";

	/**
	 * Constructor
	 */
	function init(){
		/************************************** FLUENT CONSTRUCTS *********************************************/

		// With closure
		variables.withClosure = {};
		// Module closure
		variables.thisModule  = "";
		// Groupt Pivot
		variables.onGroup     = false;
		// Routing pointer
		variables.thisRoute   = initRouteDefinition();

		// Stack of group-level middleware arrays, outermost first, so nested groups accumulate in order
		variables.groupMiddlewareStack = [];
		// Stack of group-level meta structs, outermost first, so nested groups accumulate in order
		variables.groupMetaStack       = [];
		// Named, reusable middleware bundles registered via middlewareGroup(), keyed by name
		variables.middlewareGroups     = {};

		/************************************** CONSTANTS *********************************************/

		// STATIC Valid Extensions
		variables.VALID_EXTENSIONS = "json,jsont,xml,cfm,cfml,html,htm,rss,pdf,sse";

		/**
		 * Media types whose name does not contain their extension string.
		 *
		 * Accept header matching works by testing whether the incoming media type contains the
		 * extension name, which holds for every historical extension: `application/json` contains
		 * `json`, `text/xml` contains `xml`. It does not hold for Server-Sent Events, since
		 * `text/event-stream` shares no substring with `sse`, so those types need an explicit
		 * alias here or they would never resolve.
		 */
		variables.MIME_EXTENSION_ALIASES = { "text/event-stream" : "sse" };

		/************************************** ROUTING DEFAULTS: Due to ACF11 Bugs on Properties *********************************************/

		// Main routes Routing Table
		variables.routes                  = [];
		// Module Routing Table
		variables.moduleRoutingTable      = {};
		// Namespaces Routing Table
		variables.namespaceRoutingTable   = {};
		// Loose matching flag for regex matches
		variables.looseMatching           = false;
		// Enable the interceptor by default
		variables.enabled                 = true;
		// Detect extensions flag, so it can place a 'format' variable on the rc
		variables.extensionDetection      = true;
		// Throw an exception when extension detection is invalid or not
		variables.throwOnInvalidExtension = false;
		// Initialize the valid extensions to detect
		variables.validExtensions         = variables.VALID_EXTENSIONS;
		// Initialize the base URL as empty in case the user overrides it in their own router.
		variables.baseUrl                 = "";
		// Multi domain discovery on by default
		variables.multiDomainDiscovery    = true;
		// Allow a client-supplied event to run when no route matches, by default
		variables.canOverrideEvent        = true;

		return this;
	}

	/**
	 * This method is to be implemented by the application router you create.
	 * This is where you will define all your routing.
	 */
	function configure(){
	}

	/**
	 * Helper to avoid break issues when upgrading to ColdBox 8
	 */
	function setFullRewrites(){
		variables.log.warn( "The setFullRewrites() method on the router is removed and deprecated since version 6. Please do not use anymore" );
	}

	/**
	 * This method is called by the Routing Services to make sure the router is ready for operation.
	 * This is ONLY called by the routing services and only ONCE in the Application Life-Cycle
	 */
	function startup(){
		var frontController = findNoCase( ".bx", cgi.script_name ) ? "index.bxm" : "index.cfm";

		// Verify baseUrl is still empty to default it for operation
		if ( !len( variables.baseUrl ) ) {
			variables.baseUrl = composeRoutingUrl();
		}

		// Remove any double slashes: sometimes proxies can interfere
		variables.baseURL = reReplace( variables.baseURL, "\/\/$", "/", "all" );

		// Save the base URIs and Paths in the application settings
		variables.controller
			.setSetting( "SESBaseURL", variables.baseURL )
			.setSetting( "SESBasePath", composeRoutingPath() )
			.setSetting( "HTMLBaseURL", replaceNoCase( variables.baseURL, frontController, "" ) )
			.setSetting( "HTMLBasePath", replaceNoCase( composeRoutingPath(), frontController, "" ) );
	}

	/**
	 * A quick snapshot of the router state
	 */
	struct function getMemento(){
		return variables.filter( function( k, v ){
			return ( !isCustomFunction( v ) && !isObject( v ) );
		} );
	}

	/**
	 * Verifies if an extension is valid in the Router
	 *
	 * @extension The extension to validate
	 */
	boolean function isValidExtension( required extension ){
		return variables.validExtensions.listFindNoCase( arguments.extension ) > 0;
	}

	/**
	 * Resolve a media type to a format extension when the two share no substring.
	 *
	 * @mediaType The incoming Accept header media type, e.g. `text/event-stream`
	 *
	 * @return The mapped extension, or an empty string when there is no alias
	 */
	string function getMimeExtensionAlias( required string mediaType ){
		var cleaned = arguments.mediaType
			.listFirst( ";" )
			.trim()
			.lCase();
		return variables.MIME_EXTENSION_ALIASES.keyExists( cleaned ) && isValidExtension(
			variables.MIME_EXTENSION_ALIASES[ cleaned ]
		) ? variables.MIME_EXTENSION_ALIASES[ cleaned ] : "";
	}

	/****************************************************************************************************************************/
	/* 											ROUTING TABLE METHODS															*/
	/****************************************************************************************************************************/

	/**
	 * This function tries to find a specifc route by incoming name.
	 * If you need a route from a module then append the module address: `@moduleName` or prefix it like in run event calls `moduleName:routeName` in order to find the right route.
	 *
	 * @name The name of the route
	 */
	struct function findRouteByName( required name ){
		var targetRoutes = variables.routes;
		var routeName    = arguments.name;

		// Module Routes Check
		if ( find( "@", arguments.name ) ) {
			var targetModule = getToken( arguments.name, 2, "@" );
			targetRoutes     = getModuleRoutes( targetModule );
			routeName        = getToken( arguments.name, 1, "@" );
		}
		if ( find( ":", arguments.name ) ) {
			var targetModule = getToken( arguments.name, 1, ":" );
			targetRoutes     = getModuleRoutes( targetModule );
			routeName        = getToken( arguments.name, 2, ":" );
		}

		// Find the named route or return an empty struct
		return foundRoute = targetRoutes
			.filter( function( item ){
				return ( arguments.item.name == routeName ? true : false );
			} )
			.reduce( function( results, item ){
				return item;
			}, {} );
	}

	/**
	 * Register modules routes in the specified position in the main routing table, and returns itself
	 *
	 * @pattern The pattern to match against the URL
	 * @module  The module to load routes for
	 * @append  Whether the module entry point route should be appended or pre-pended to the main routes array. By default we append to the end of the array
	 *
	 * @return Router
	 */
	function addModuleRoutes(
		required pattern,
		required module,
		boolean append = true
	){
		var mConfig = variables.controller.getSetting( "modules" );

		// Verify module exists and loaded
		if ( NOT structKeyExists( mConfig, arguments.module ) ) {
			throw(
				message = "Error loading module routes as the module requested '#arguments.module#' is not loaded.",
				detail  = "The loaded modules are: #structKeyList( mConfig )#",
				type    = "SES.InvalidModuleName"
			);
		}

		// Create the module routes container if it does not exist already
		if ( NOT structKeyExists( variables.moduleRoutingTable, arguments.module ) ) {
			variables.moduleRoutingTable[ arguments.module ] = [];
		}

		// Store the entry point for the module routes.
		addRoute(
			pattern       = arguments.pattern,
			moduleRouting = arguments.module,
			append        = arguments.append
		);

		// A pre-pended entry point must not sit in front of a longer entry point that starts with it
		if ( !arguments.append ) {
			moveEntryPointAfterLongerOnes( arguments.module );
		}

		// Process module resources
		mConfig
			.find( arguments.module )
			.resources
			.each( function( item ){
				item.module = module;
				resources( argumentCollection = item );
			} );

		// Process module routes
		mConfig
			.find( arguments.module )
			.routes
			.each( function( item ){
				if ( isSimpleValue( item ) ) {
					// prepare module pivot
					variables.thisModule = module;
					// Include it via conventions using declared route
					includeRoutes( location = mConfig[ module ].mapping & "/" & item );
					// Remove pivot
					variables.thisModule = "";
				} else if ( !reFindNoCase( "\/?\:handler\/\:action", item.pattern ) ) {
					item.module = module;
					addRoute( argumentCollection = item );
				}
			} );

		return this;
	}

	/**
	 * Routing stops at the first module entry point that matches the incoming URL. So an entry point
	 * like `api/` must come after a longer one that starts with it, like `api/v2/`, or the shorter
	 * one would capture every request meant for the longer one.
	 *
	 * This moves the given module's entry point to right after the last longer entry point that starts with it.
	 * If there is none, nothing moves.
	 *
	 * @module The module whose entry point was just pre-pended
	 *
	 * @return Router
	 */
	private function moveEntryPointAfterLongerOnes( required module ){
		var routeCount = arrayLen( variables.routes );
		var entryIndex = 0;

		// Find this module's entry point
		for ( var i = 1; i <= routeCount; i++ ) {
			if ( variables.routes[ i ].moduleRouting == arguments.module ) {
				entryIndex = i;
				break;
			}
		}
		if ( !entryIndex ) {
			return this;
		}

		// Find the last longer module entry point that starts with this one. Patterns always end in `/`,
		// so `api/` is the start of `api/v2/` but not of `apiary/`
		var entryPoint = variables.routes[ entryIndex ];
		var patternLen = len( entryPoint.pattern );
		var lastLonger = 0;
		for ( var i = entryIndex + 1; i <= routeCount; i++ ) {
			var thisRoute = variables.routes[ i ];
			if (
				len( thisRoute.moduleRouting )
				&&
				len( thisRoute.pattern ) > patternLen
				&&
				left( thisRoute.pattern, patternLen ) == entryPoint.pattern
			) {
				lastLonger = i;
			}
		}
		if ( !lastLonger ) {
			return this;
		}

		// Move it to right after that longer entry point
		arrayDeleteAt( variables.routes, entryIndex );
		if ( lastLonger == routeCount ) {
			arrayAppend( variables.routes, entryPoint );
		} else {
			arrayInsertAt( variables.routes, lastLonger, entryPoint );
		}

		return this;
	}

	/**
	 * Remove a module's routing table and registration points and return itself
	 *
	 * @module The module to remove
	 *
	 * @return Router
	 */
	function removeModuleRoutes( required module ){
		// remove all module routes
		structDelete( variables.moduleRoutingTable, arguments.module );
		// remove module routing entry point
		variables.routes = variables.routes.filter( function( item ){
			return ( item.moduleRouting != module );
		} );

		return this;
	}

	/**
	 * Get a module's routes array
	 *
	 * @module The module to get
	 */
	array function getModuleRoutes( required module ){
		if ( structKeyExists( variables.moduleRoutingTable, arguments.module ) ) {
			return variables.moduleRoutingTable[ arguments.module ];
		}
		throw(
			message = "Module routes for #arguments.module# do not exists",
			detail  = "Loaded module routes are #structKeyList( variables.moduleRoutingTable )#",
			type    = "SES.InvalidModuleException"
		);
	}

	/**
	 * Register a namespace in the specified position in the main routing table, and returns itself
	 *
	 * @pattern   The pattern to match against the URL.
	 * @namespace The name of the namespace to register
	 * @append    Whether the route should be appended or pre-pended to the array. By default we append to the end of the array
	 *
	 * @return Router
	 */
	function addNamespace(
		required pattern,
		required namespace,
		boolean append = "true"
	){
		// Create the namespace routes container if it does not exist already, as we could create many patterns that point to the same namespace
		if ( NOT structKeyExists( variables.namespaceRoutingTable, arguments.namespace ) ) {
			variables.namespaceRoutingTable[ arguments.namespace ] = [];
		}

		// Store the entry point for the namespace
		addRoute(
			pattern          = arguments.pattern,
			namespaceRouting = arguments.namespace,
			append           = arguments.append
		);

		return this;
	}

	/**
	 * Get a namespace routes array
	 *
	 * @namespace The namespace to get
	 */
	array function getNamespaceRoutes( required namespace ){
		if ( structKeyExists( variables.namespaceRoutingTable, arguments.namespace ) ) {
			return variables.namespaceRoutingTable[ arguments.namespace ];
		}

		throw(
			message = "Namespace routes for #arguments.namespace# do not exists",
			detail  = "Loaded namespace routes are #structKeyList( variables.namespaceRoutingTable )#",
			type    = "SES.InvalidNamespaceException"
		);
	}

	/**
	 * Remove a namespace's routing table and registration points and return itself
	 *
	 * @namespace The namespace to remove
	 *
	 * @return Router
	 */
	function removeNamespaceRoutes( required namespace ){
		// remove all namespace routes
		structDelete( variables.namespaceRoutingTable, arguments.namespace );

		// remove namespace routing entry points
		variables.routes = variables.routes.filter( function( item ){
			return ( item.namespaceRouting != namespace );
		} );

		return this;
	}

	/****************************************************************************************************************************/
	/* 											ROUTE REGISTRATION METHODS														*/
	/****************************************************************************************************************************/

	/**
	 * process a with closure
	 *
	 * @args The arguments to process
	 *
	 * @return Router
	 */
	function processWith( required args ){
		// only process arguments once per addRoute() call.
		if ( structKeyExists( arguments.args, "$$withProcessed" ) ) {
			return this;
		}

		variables.withClosure
			.filter( ( key, value ) => {
				return !isNull( arguments.value );
			} )
			.each( ( key, value ) => {
				// Verify if the key does not exist in incoming but it does in with, so default it
				if ( NOT structKeyExists( args, key ) ) {
					args[ key ] = value;
				}
				// If it does exist in the incoming arguments and simple value, then we prefix, complex values are ignored.
				else if ( isSimpleValue( args[ key ] ) AND NOT isBoolean( args[ key ] ) ) {
					args[ key ] = value & args[ key ];
				}
			} );

		args.$$withProcessed = true;

		return this;
	}

	/**
	 * You can pass any route option via the <code>options</code> structure and those values will be prefixed against
	 * any routing values done within the <code>body</code> closure.
	 *
	 * <pre>
	 * group( { pattern="/api", target="api", handler="api" }, function( options ){
	 * 	route( "/", "main.index" );
	 *  route( "/echo", "echo" );
	 * 	route( "/users/:id" ).withAction( { get : "index", post : "save" } ).toHandler( "users" );
	 * } )
	 * </pre>
	 *
	 * @options The route options that match routing, look at the <code>addRoute()</code> method. A `middleware` array (same target values <code>middleware()</code> accepts) applies to every route registered within the body, ahead of any middleware the route registers for itself. A `meta` struct is merged into the meta of every route registered within the body, the route's own <code>meta()</code> values win on conflict.
	 * @body    The closure or lambda to contain all the routing methods to be grouped with the options data.
	 */
	function group( struct options = {}, body ){
		// Mark the group
		variables.onGroup = true;

		// set the withClosure
		variables.withClosure.append( arguments.options );
		// Push this group's middleware onto the stack - arrays aren't part of the withClosure
		// default/prefix merge, so they're inherited via their own stack instead. Pushed even when
		// empty so the stack depth always matches the current group nesting depth. Entries are
		// normalized to the same { target, point } shape middleware() produces - options.middleware
		// may be a single target (not wrapped in an array), a struct missing its own `point`, or the
		// name of a middlewareGroup() bundle, which normalizeMiddlewareEntries() expands in place.
		var groupMiddleware = structKeyExists( arguments.options, "middleware" ) ? arguments.options.middleware : [];
		variables.groupMiddlewareStack.append( normalizeMiddlewareEntries( groupMiddleware ) );
		// Same for meta: structs aren't part of the withClosure default/prefix merge either, so a
		// group's meta is inherited via its own stack. Pushed even when empty to keep the depth in sync.
		variables.groupMetaStack.append(
			structKeyExists( arguments.options, "meta" ) && isStruct( arguments.options.meta ) ? arguments.options.meta : {}
		);

		try {
			// Execute the body
			arguments.body( arguments.options );
		} finally {
			// Pivot out of the group and do cleanup - always, even if the body threw, so a failed
			// registration can't leak this group's middleware/meta/options into whatever registers next.
			variables.groupMiddlewareStack.deleteAt( variables.groupMiddlewareStack.len() );
			variables.groupMetaStack.deleteAt( variables.groupMetaStack.len() );
			variables.onGroup     = false;
			variables.withClosure = {};
		}

		return this;
	}

	/**
	 * Create all RESTful routes for a resource. It will provide automagic mappings between HTTP verbs and URLs to event handlers and actions.
	 *
	 * By convention the following rules apply
	 * - The name of the resource maps to the name of the event handler
	 * - The default paremeter name is called `:id`
	 * - The available actions are: index, new, create, show, edit, update, delete
	 *
	 * Example: `resource = photos` Then we will create the following routes:
	 * - `/photos` : `GET` -> `photos.index` Display a list of photos
	 * - `/photos/new` : `GET` -> `photos.new` Returns an HTML form for creating a new photo
	 * - `/photos` : `POST` -> `photos.create` Create a new photo
	 * - `/photos/:id` : `GET` -> `photos.show` Display a specific photo
	 * - `/photos/:id/edit` : `GET` -> `photos.edit` Return an HTML form for editing a photo
	 * - `/photos/:id` : `PUT/PATCH` -> `photos.update` Update a specific photo
	 * - `/photos/:id` : `DELETE` -> `photos.delete` Delete a specific photo
	 *
	 * @resource      The name of a single resource to map
	 * @handler       The handler for the route. Defaults to the resource name.
	 * @parameterName The name of the id/parameter for the resource. Defaults to `id`.
	 * @only          Limit routes created with only this list or array of actions, e.g. "index,show"
	 * @except        Exclude routes with an except list or array of actions, e.g. "show"
	 * @module        If passed, the module these resources will be attached to.
	 * @namespace     If passed, the namespace these resources will be attached to.
	 * @pattern       If passed, the actual URL pattern to use, else it defaults to `/#arguments.resource#` the name of the resource.
	 * @meta          A struct of metadata to store with ALL the routes created from this resource
	 */
	function resources(
		required resource,
		handler,
		parameterName    = "id",
		only             = [],
		except           = [],
		string module    = "",
		string namespace = "",
		string pattern   = "",
		struct meta      = {}
	){
		// Inflate incoming arguments if not arrays
		if ( !isArray( arguments.only ) ) {
			arguments.only = listToArray( arguments.only );
		}
		if ( !isArray( arguments.except ) ) {
			arguments.except = listToArray( arguments.except );
		}

		// Init the action set
		var actionSet   = {};
		// Default pattern or look at the incoming pattern sent?
		var thisPattern = ( len( arguments.pattern ) ? arguments.pattern : "/#arguments.resource#" );

		// Edit Route: /:pattern/:id/edit
		actionSet = filterRouteActions(
			{ GET : "edit" },
			arguments.only,
			arguments.except
		);
		if ( !structIsEmpty( actionSet ) ) {
			var routeArgs = {
				pattern   : "#thisPattern#/:#arguments.parameterName#/edit",
				name      : "#isNull( arguments.handler ) ? arguments.resource : arguments.handler#.edit",
				handler   : isNull( arguments.handler ) ? arguments.resource : arguments.handler,
				action    : actionSet,
				module    : arguments.module,
				namespace : arguments.namespace,
				meta      : arguments.meta
			};

			// process a with closure if not empty
			if ( !variables.withClosure.isEmpty() ) {
				processWith( routeArgs );
			}

			addRoute( argumentCollection = routeArgs );
		}

		// New Route: /:pattern/new
		actionSet = filterRouteActions(
			{ GET : "new" },
			arguments.only,
			arguments.except
		);
		if ( !structIsEmpty( actionSet ) ) {
			var routeArgs = {
				pattern   : "#thisPattern#/new",
				name      : "#isNull( arguments.handler ) ? arguments.resource : arguments.handler#.new",
				handler   : isNull( arguments.handler ) ? arguments.resource : arguments.handler,
				action    : actionSet,
				module    : arguments.module,
				namespace : arguments.namespace,
				meta      : arguments.meta
			};

			// process a with closure if not empty
			if ( !variables.withClosure.isEmpty() ) {
				processWith( routeArgs );
			}

			addRoute( argumentCollection = routeArgs );
		}

		// Update, Delete, Show Routes: /:pattern/:id
		actionSet = filterRouteActions(
			{
				PUT    : "update",
				PATCH  : "update",
				DELETE : "delete",
				GET    : "show"
			},
			arguments.only,
			arguments.except
		);
		if ( !structIsEmpty( actionSet ) ) {
			var routeArgs = {
				pattern   : "#thisPattern#/:#arguments.parameterName#",
				name      : "#isNull( arguments.handler ) ? arguments.resource : arguments.handler#.process",
				handler   : isNull( arguments.handler ) ? arguments.resource : arguments.handler,
				action    : actionSet,
				module    : arguments.module,
				namespace : arguments.namespace,
				meta      : arguments.meta
			};

			// process a with closure if not empty
			if ( !variables.withClosure.isEmpty() ) {
				processWith( routeArgs );
			}

			addRoute( argumentCollection = routeArgs );
		}

		// Index + Create
		actionSet = filterRouteActions(
			{ GET : "index", POST : "create" },
			arguments.only,
			arguments.except
		);
		if ( !structIsEmpty( actionSet ) ) {
			var routeArgs = {
				pattern   : "#thisPattern#",
				name      : "#isNull( arguments.handler ) ? arguments.resource : arguments.handler#",
				handler   : isNull( arguments.handler ) ? arguments.resource : arguments.handler,
				action    : actionSet,
				module    : arguments.module,
				namespace : arguments.namespace,
				meta      : arguments.meta
			};

			// process a with closure if not empty
			if ( !variables.withClosure.isEmpty() ) {
				processWith( routeArgs );
			}

			addRoute( argumentCollection = routeArgs );
		}

		return this;
	}

	/**
	 * Create all API RESTful routes for a resource. It will provide automagic mappings between HTTP verbs and URLs to event handlers and actions.
	 *
	 * By convention the following rules apply
	 * - The name of the resource maps to the name of the event handler
	 * - The default paremeter name is called `:id`
	 * - The available actions are: index, create, show, update, delete
	 *
	 * Example: `resource = photos` Then we will create the following routes:
	 * - `/photos` : `GET` -> `photos.index` Get a list of photos from the API
	 * - `/photos` : `POST` -> `photos.create` Create a new photo
	 * - `/photos/:id` : `GET` -> `photos.show` Get a specific photo from the API
	 * - `/photos/:id` : `PUT/PATCH` -> `photos.update` Update a specific photo
	 * - `/photos/:id` : `DELETE` -> `photos.delete` Delete a specific photo
	 *
	 * @resource      The name of a single resource to map
	 * @handler       The handler for the route. Defaults to the resource name.
	 * @parameterName The name of the id/parameter for the resource. Defaults to `id`.
	 * @only          Limit routes created with only this list or array of actions, e.g. "index,show"
	 * @except        Exclude routes with an except list or array of actions, e.g. "show"
	 * @module        If passed, the module these resources will be attached to.
	 * @namespace     If passed, the namespace these resources will be attached to.
	 * @pattern       If passed, the actual URL pattern to use, else it defaults to `/#arguments.resource#` the name of the resource.
	 * @meta          A struct of metadata to store with ALL the routes created from this resource
	 */
	function apiResources(
		required resource,
		handler,
		parameterName    = "id",
		only             = [],
		except           = [ "new", "edit" ],
		string module    = "",
		string namespace = "",
		string pattern   = "",
		struct meta      = {}
	){
		return this.resources( argumentCollection = arguments );
	}

	/**
	 * Adds a route to dispatch and returns itself.
	 *
	 * @pattern               The pattern to match against the URL.
	 * @handler               The handler to execute if pattern matched.
	 * @action                The action in a handler to execute if a pattern is matched.  This can also be a structure based on the HTTP method(GET,POST,PUT,DELETE). ex: {GET:'show', PUT:'update', DELETE:'delete', POST:'save'}
	 * @packageResolverExempt If this is set to true, then the interceptor will not try to do handler package resolving. Else a package will always be resolved. Only works if :handler is in a pattern
	 * @view                  The view to dispatch if pattern matches.  No event will be fired, so handler,action will be ignored.
	 * @viewNoLayout          If view is chosen, then you can choose to override and not display a layout with the view. Else the view renders in the assigned layout.
	 * @valuePairTranslation  Activate convention name value pair translations or not. Turned on by default
	 * @constraints           A structure of regex constraint overrides for variable placeholders. The key is the name of the variable, the value is the regex to try to match.
	 * @module                The module to add this route to
	 * @moduleRouting         Called internally by addModuleRoutes to add a module routing route.
	 * @namespace             The namespace to add this route to
	 * @namespaceRouting      Called internally by addNamespaceRoutes to add a namespaced routing route.
	 * @ssl                   Makes the route an SSL only route if true, else it can be anything. If an ssl only route is hit without ssl, the interceptor will redirect to it via ssl
	 * @append                Whether the route should be appended or pre-pended to the array. By default we append to the end of the array
	 * @response              An HTML response string to send back or a closure to be executed that should return the response. The closure takes in a 'params' struct of all matched params and the string will be parsed with the named value pairs as ${param}
	 * @statusCode            The HTTP status code to send to the browser response.
	 * @condition             A closure or UDF to execute that MUST return true to use route if matched or false and continue.
	 * @name                  The name of the route
	 * @domain                The domain to match, including wildcards
	 * @redirect              If used, then the route will dispatch a relocation to this value as the new route using the `statuCode` default of 301 (Permanent) or if you define a `statusCode` we will use that.
	 * @event                 The event to execute if route matches
	 * @verbs                 The allowed HTTP Verbs for the route
	 * @layout                The view layout to use
	 * @headers               The HTTP headers to attach to the response if route matches
	 * @rc                    The RC name value pairs to attach if the response matches
	 * @prc                   The PRC name value pairs to attach if the response matches
	 * @viewModule            The module the view belongs to
	 * @layoutModule          The module the layout belongs to
	 * @meta                  Additional metadata to add to the incoming route
	 *
	 * @return SES
	 */
	function addRoute(
		required string pattern,
		string handler                = "",
		any action                    = "",
		boolean packageResolverExempt = "false",
		string view                   = "",
		boolean viewNoLayout          = "false",
		boolean valuePairTranslation  = "true",
		any constraints               = structNew(),
		string module                 = "",
		string moduleRouting          = "",
		string namespace              = "",
		string namespaceRouting       = "",
		boolean ssl                   = "false",
		boolean append                = "true",
		any response                  = "",
		numeric statusCode            = 200,
		any condition                 = "",
		string name                   = "",
		string domain                 = "",
		redirect                      = "",
		string event                  = "",
		string verbs                  = "",
		string layout                 = "",
		struct headers                = {},
		struct rc                     = {},
		struct prc                    = {},
		string viewModule             = "",
		string layoutModule           = "",
		struct meta                   = {},
		boolean sse                   = "false",
		any sseCallback               = "",
		boolean ai                    = "false",
		any aiRunnable                = "",
		boolean mcp                   = "false",
		string mcpServer              = "",
		boolean gateway               = "false",
		string gatewayName            = "",
		any gatewaySession            = "",
		array middleware              = [],
		array withoutMiddleware       = [],
		boolean cache                 = "false",
		any cacheTimeout              = "",
		any cacheLastAccessTimeout    = "",
		string cacheProvider          = "template",
		any cacheSuffix               = "",
		string cacheInclude           = "*",
		string cacheExclude           = "",
		any cacheFilter               = "",
		boolean etag                  = "false",
		boolean etagWeak              = "false",
		boolean lastModified          = "false",
		string cacheControl           = ""
	){
		// The route construct we will save
		var thisRoute = {};
		var thisRegex = 0;

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() && !variables.onGroup ) {
			processWith( arguments );
		}

		// module pivot point
		if ( len( variables.thisModule ) ) {
			arguments.module = variables.thisModule;
		}

		// Process all incoming arguments into the route to store
		thisRoute.append( arguments );

		// Inherit group-level middleware (outermost group first), followed by this route's own
		// entries registered via .middleware(). Arrays don't participate in processWith()'s
		// default/prefix merge, so group inheritance is tracked explicitly on its own stack.
		if ( variables.groupMiddlewareStack.len() ) {
			var inheritedMiddleware = [];
			for ( var groupEntries in variables.groupMiddlewareStack ) {
				inheritedMiddleware.append( groupEntries, true );
			}
			inheritedMiddleware.append( thisRoute.middleware, true );
			thisRoute.middleware = inheritedMiddleware;
		}

		// Inherit group-level meta (outermost group first). Keys are merged shallowly, an inner group
		// overrides an outer one and the route's own meta, registered via .meta(), wins over them all.
		if ( variables.groupMetaStack.len() ) {
			var inheritedMeta = {};
			for ( var groupMeta in variables.groupMetaStack ) {
				inheritedMeta.append( groupMeta );
			}
			inheritedMeta.append( thisRoute.meta );
			thisRoute.meta = inheritedMeta;
		}

		// Strip any middleware this route opted out of via withoutMiddleware() - matched by target
		// name (a WireBox ID) or by the middlewareGroup() name an entry was expanded from. "*"
		// strips everything, inherited or this route's own. Closures/objects have no name to match,
		// so they can only be excluded by not attaching them in the first place.
		if ( thisRoute.withoutMiddleware.len() ) {
			if ( thisRoute.withoutMiddleware.findNoCase( "*" ) ) {
				thisRoute.middleware = [];
			} else {
				var filteredMiddleware = [];
				for ( var mwEntry in thisRoute.middleware ) {
					var excludedByTarget = isSimpleValue( mwEntry.target ) && thisRoute.withoutMiddleware.findNoCase(
						mwEntry.target
					);
					var excludedByGroup = mwEntry.keyExists( "group" ) && thisRoute.withoutMiddleware.findNoCase(
						mwEntry.group
					);
					if ( !excludedByTarget && !excludedByGroup ) {
						filteredMiddleware.append( mwEntry );
					}
				}
				thisRoute.middleware = filteredMiddleware;
			}
		}

		// Cleanup Route: Add trailing / to make it easier to parse
		if ( right( thisRoute.pattern, 1 ) IS NOT "/" ) {
			thisRoute.pattern = thisRoute.pattern & "/";
		}

		// Cleanup initial /, not needed if found.
		if ( left( thisRoute.pattern, 1 ) IS "/" ) {
			if ( thisRoute.pattern neq "/" ) {
				thisRoute.pattern = right( thisRoute.pattern, len( thisRoute.pattern ) - 1 );
			}
		}

		// Check for existing route matches
		var matchingRoutes = variables.routes.filter( function( route ){
			return (
				// Always register a new route when a condition is specified on either route
				isSimpleValue( thisRoute.condition ) && isSimpleValue( route.condition )
				&&
				route.pattern == thisRoute.pattern
				&&
				route.domain == thisRoute.domain
				&&
				route.module == thisRoute.module
				&&
				route.namespace == thisRoute.namespace
			);
		} );
		if ( !matchingRoutes.isEmpty() ) {
			var matchingRoute   = matchingRoutes[ 1 ];
			// collect action:
			var actions         = {};
			var matchingActions = isStruct( matchingRoute.action ) ? matchingRoute.action : {};
			structAppend( actions, matchingActions, true );
			if ( matchingRoute.event != "" ) {
				for ( var verb in matchingRoute.verbs ) {
					structInsert( actions, verb, matchingRoute.event );
				}
			}
			var thisRouteActions = isStruct( thisRoute.action ) ? thisRoute.action : {};
			for ( var newActionVerb in thisRouteActions ) {
				var newEvent = thisRouteActions[ newActionVerb ];
				if ( thisRoute.handler != "" && thisRoute.handler != matchingRoute.handler ) {
					newEvent = thisRoute.handler & "." & newEvent;
				}
				if ( actions.keyExists( newActionVerb ) && variables.log.canWarn() ) {
					variables.log.warn(
						"Duplicate HTTP verb found when merging routing for pattern: [#thisRoute.pattern#]. Changing #uCase( newActionVerb )# action from [#actions[ newActionVerb ]#] to [#newEvent#]",
						{ existingRoute : matchingRoute, newRoute : thisRoute }
					);
				}
				actions[ newActionVerb ] = newEvent;
			}
			if ( thisRoute.event != "" ) {
				for ( var verb in thisRoute.verbs ) {
					structInsert( actions, verb, thisRoute.event );
				}
			}
			matchingRoute.action = actions;
			matchingRoute.verbs  = structKeyList( actions );
			matchingRoute.event  = "";
			return this;
		}

		// Check if we have optional args by looking for a ?
		if ( findNoCase( "?", thisRoute.pattern ) AND NOT findNoCase( "regex:", thisRoute.pattern ) ) {
			processRouteOptionals( thisRoute );
			return this;
		}

		// Init the matching variables and pattern parameters
		thisRoute[ "regexPattern" ]  = "";
		thisRoute[ "patternParams" ] = [];

		// Check for / pattern
		if ( len( thisRoute.pattern ) eq 1 ) {
			thisRoute.regexPattern = "/";
		}

		// Process the route as a regex pattern
		for ( var x = 1; x lte listLen( thisRoute.pattern, "/" ); x++ ) {
			// Pattern and Pattern Param
			var thisPattern      = listGetAt( thisRoute.pattern, x, "/" );
			var thisPatternParam = replace( listFirst( thisPattern, "-" ), ":", "" );

			// Detect Optional Types
			var patternType = "alphanumeric";
			if ( findNoCase( "-numeric", thisPattern ) ) {
				patternType = "numeric";
			}
			if ( findNoCase( "-alpha", thisPattern ) ) {
				patternType = "alpha";
			}
			if ( findNoCase( "-regex:", thisPattern ) ) {
				patternType = "regexParam";
			} else if ( findNoCase( "regex:", thisPattern ) ) {
				patternType = "regex";
			}

			// Pattern Type Regex
			switch ( patternType ) {
				// CUSTOM REGEX for static route parts
				case "regex": {
					thisRegex = replaceNoCase( thisPattern, "regex:", "" );
					break;
				}

				// CUSTOM REGEX for route param
				case "regexParam": {
					// Pull out Regex Pattern
					thisRegex = reReplace( thisPattern, ":.*?-regex:", "" );
					// Add Route Param
					arrayAppend( thisRoute.patternParams, thisPatternParam );
					break;
				}

				// ALPHANUMERICAL OPTIONAL
				case "alphanumeric": {
					if ( find( ":", thisPattern ) ) {
						thisRegex = "(" & reReplace( thisPattern, ":(.[^-]*)", "[^/]" );
						// Check Digits Repetions
						if ( find( "{", thisPattern ) ) {
							thisRegex = listFirst( thisRegex, "{" ) & "{#listLast( thisPattern, "{" )#)";
							arrayAppend(
								thisRoute.patternParams,
								replace( listFirst( thisPattern, "{" ), ":", "" )
							);
						} else {
							thisRegex = thisRegex & "+?)";
							arrayAppend( thisRoute.patternParams, thisPatternParam );
						}
						// Override Constraints with your own REGEX
						if ( structKeyExists( thisRoute.constraints, thisPatternParam ) ) {
							thisRegex = thisRoute.constraints[ thisPatternParam ];
						}
					} else {
						thisRegex = thisPattern;
					}
					break;
				}

				// NUMERICAL OPTIONAL
				case "numeric": {
					// Convert to Regex Pattern
					thisRegex = "(" & reReplace( thisPattern, ":.*?-numeric", "[0-9]" );
					// Check Digits
					if ( find( "{", thisPattern ) ) {
						thisRegex = listFirst( thisRegex, "{" ) & "{#listLast( thisPattern, "{" )#)";
					} else {
						thisRegex = thisRegex & "+?)";
					}
					// Add Route Param
					arrayAppend( thisRoute.patternParams, thisPatternParam );
					break;
				}

				// ALPHA OPTIONAL
				case "alpha": {
					// Convert to Regex Pattern
					thisRegex = "(" & reReplace( thisPattern, ":.*?-alpha", "[a-zA-Z]" );
					// Check Digits
					if ( find( "{", thisPattern ) ) {
						thisRegex = listFirst( thisRegex, "{" ) & "{#listLast( thisPattern, "{" )#)";
					} else {
						thisRegex = thisRegex & "+?)";
					}
					// Add Route Param
					arrayAppend( thisRoute.patternParams, thisPatternParam );
					break;
				}
			}
			// end pattern type detection switch

			// Add Regex Created To Pattern
			thisRoute.regexPattern = thisRoute.regexPattern & thisRegex & "/";
		}
		// end looping of pattern optionals

		// Process Sub-Domain Routing
		thisRoute[ "domainParams" ] = [];
		thisRoute[ "regexDomain" ]  = "^";
		if ( structKeyExists( thisRoute, "domain" ) ) {
			// Process the route as a regex pattern
			for ( var x = 1; x lte listLen( thisRoute.domain, "." ); x++ ) {
				// Pattern and Pattern Param
				var thisDomain      = listGetAt( thisRoute.domain, x, "." );
				var thisDomainParam = replace( listFirst( thisDomain, "-" ), ":", "" );

				// Detect Optional Types
				patternType = "alphanumeric";
				if ( findNoCase( "-numeric", thisDomain ) ) {
					patternType = "numeric";
				}
				if ( findNoCase( "-alpha", thisDomain ) ) {
					patternType = "alpha";
				}
				// This is a prefix like above to match a param (creates rc variable)
				if ( findNoCase( "-regex:", thisDomain ) ) {
					patternType = "regexParam";
				}
				// This is a placeholder for static text in the route
				else if ( findNoCase( "regex:", thisDomain ) ) {
					patternType = "regex";
				}

				// Pattern Type Regex
				switch ( patternType ) {
					// CUSTOM REGEX for static route parts
					case "regex": {
						thisRegex = replaceNoCase( thisDomain, "regex:", "" );
						break;
					}
					// CUSTOM REGEX for route param
					case "regexParam": {
						// Pull out Regex Pattern
						thisRegex = reReplace( thisDomain, ":.*?-regex:", "" );
						// Add Route Param
						arrayAppend( thisRoute.domainParams, thisDomainParam );
						break;
					}
					// ALPHANUMERICAL OPTIONAL
					case "alphanumeric": {
						if ( find( ":", thisDomain ) ) {
							thisRegex = "(" & reReplace( thisDomain, ":(.[^-]*)", "[^\/\.]" );
							// Check Digits Repetions
							if ( find( "{", thisDomain ) ) {
								thisRegex = listFirst( thisRegex, "{" ) & "{#listLast( thisDomain, "{" )#)";
								arrayAppend(
									thisRoute.domainParams,
									replace( listFirst( thisDomain, "{" ), ":", "" )
								);
							} else {
								thisRegex = thisRegex & "+?)";
								arrayAppend( thisRoute.domainParams, thisDomainParam );
							}
							// Override Constraints with your own REGEX
							if ( structKeyExists( thisRoute.constraints, thisDomainParam ) ) {
								thisRegex = thisRoute.constraints[ thisDomainParam ];
							}
						} else {
							thisRegex = thisDomain;
						}
						break;
					}
					// NUMERICAL OPTIONAL
					case "numeric": {
						// Convert to Regex Pattern
						thisRegex = "(" & reReplace( thisDomain, ":.*?-numeric", "[0-9]" );
						// Check Digits
						if ( find( "{", thisDomain ) ) {
							thisRegex = listFirst( thisRegex, "{" ) & "{#listLast( thisDomain, "{" )#)";
						} else {
							thisRegex = thisRegex & "+?)";
						}
						// Add Route Param
						arrayAppend( thisRoute.domainParams, thisDomainParam );
						break;
					}
					// ALPHA OPTIONAL
					case "alpha": {
						// Convert to Regex Pattern
						thisRegex = "(" & reReplace( thisDomain, ":.*?-alpha", "[a-zA-Z]" );
						// Check Digits
						if ( find( "{", thisDomain ) ) {
							thisRegex = listFirst( thisRegex, "{" ) & "{#listLast( thisDomain, "{" )#)";
						} else {
							thisRegex = thisRegex & "+?)";
						}
						// Add Route Param
						arrayAppend( thisRoute.domainParams, thisDomainParam );
						break;
					}
				}
				// end pattern type detection switch

				// Add Regex Created To Pattern
				thisRoute.regexDomain = thisRoute.regexDomain & thisRegex & ".";
			}
			// end looping of pattern optionals
			if ( right( thisRoute.regexDomain, 1 ) == "." ) {
				thisRoute.regexDomain = left( thisRoute.regexDomain, len( thisRoute.regexDomain ) - 1 );
			}
		}

		// Pre-parse response string placeholders so renderResponse() skips regex on every request
		if ( isSimpleValue( thisRoute.response ) && len( thisRoute.response ) ) {
			thisRoute.responsePlaceholders = reMatchNoCase( "{[^{]+?}", thisRoute.response ).map( function( token ){
				return {
					token : token,
					key   : reReplaceNoCase( token, "({|})", "", "all" )
				};
			} );
		} else {
			thisRoute.responsePlaceholders = [];
		}

		// Add it to the corresponding routing table
		// MODULES
		if ( len( arguments.module ) ) {
			// Append or PrePend
			if ( arguments.append ) {
				getModuleRoutes( arguments.module ).append( thisRoute );
			} else {
				getModuleRoutes( arguments.module ).prePend( thisRoute );
			}
		}
		// NAMESPACES
		else if ( len( arguments.namespace ) ) {
			// Append or PrePend
			if ( arguments.append ) {
				getNamespaceRoutes( arguments.namespace ).append( thisRoute );
			} else {
				getNamespaceRoutes( arguments.namespace ).prePend( thisRoute );
			}
		}
		// Default Routing Table
		else {
			// Append or PrePend
			if ( arguments.append ) {
				variables.routes.append( thisRoute );
			} else {
				variables.routes.prePend( thisRoute );
			}
		}

		return this;
	}

	/****************************************************************************************************************************/
	/* 													NEW ROUTING DSL														*/
	/****************************************************************************************************************************/

	/**
	 * Construct a route definition construct
	 */
	private struct function initRouteDefinition(){
		// Reset a group with closure
		if ( !variables.onGroup ) {
			variables.withClosure = {};
		}
		return routeDefinitionShape();
	}

	/**
	 * The canonical struct shape of a registered route. Side-effect free - used both to seed a
	 * new route definition (initRouteDefinition()) and for pure introspection
	 * (getRouteDefinitionKeys()), which must not reset any in-flight fluent registration state.
	 */
	private struct function routeDefinitionShape(){
		return {
			"action"                 : "", // The action to execute
			"append"                 : true, // Was this route appended or pre/prended
			"condition"              : "", // The condition closure which must be true for the route to match
			"constraints"            : {}, // If we have any regex constraints on placeholders.
			"domain"                 : "", // The domain attached to the route
			"event"                  : "", // The full event syntax to execute
			"handler"                : "", // The handler to execute
			"headers"                : {}, // The HTTP response headers to respond with
			"layout"                 : "", // The layout to proxy to
			"layoutModule"           : "", // If the layout comes from a module
			"meta"                   : {}, // Route metadata if any
			"middleware"             : [], // Route-scoped middleware entries: [ { target, point } ]
			"module"                 : "", // The module event we must execute
			"moduleRouting"          : "", // This routes to a module
			"name"                   : "", // The named route
			"namespace"              : "", // The namespace this route belongs to
			"namespaceRouting"       : "", // This routes to a namespace
			"packageResolverExempt"  : false, // If true, it does not resolve packages by convention, by default we do
			"pattern"                : "", // The regex pattern used for matching
			"prc"                    : {}, // The PRC params to add incorporate if matched
			"rc"                     : {}, // The RC params to add incorporate if matched
			"redirect"               : "", // The redirection location
			"response"               : "", // Do we have an inline response closure
			"responsePlaceholders"   : [], // Pre-parsed {token} list for string responses
			"sse"                    : false, // Flag indicating this route streams Server-Sent Events
			"sseCallback"            : "", // The streaming closure for SSE routes
			"ssl"                    : false, // Are we forcing SSL
			"statusCode"             : 200, // The response status code
			"valuePairTranslation"   : true, // If we translate name-value pairs in the URL by convention
			"verbs"                  : "", // The HTTP Verbs allowed
			"view"                   : "", // The view to proxy to
			"viewModule"             : "", // If the view comes from a module
			"viewNoLayout"           : false, // If we use a layout or not
			"withoutMiddleware"      : [], // Middleware target/group names excluded from this route
			// AI Routing
			"ai"                     : false, // Flag indicating this is an AI runnable route
			"aiRunnable"             : "", // The AI runnable WireBox ID or instance
			// MCP Routing
			"mcp"                    : false, // Flag indicating this is an MCP server route
			"mcpServer"              : "", // The MCP server name to expose
			// AI Gateway Routing
			"gateway"                : false, // Flag indicating this is an AI gateway route
			"gatewayName"            : "", // The gateway name this route is pinned to, empty for a :gateway placeholder mount
			"gatewaySession"         : "", // The GatewaySession WireBox ID or instance inbound messages dispatch into
			// Route-Level Caching - overrides the handler's own cache="true" annotation when true
			"cache"                  : false, // Flag indicating this route caches its output
			"cacheTimeout"           : "", // Cache timeout, in minutes. Blank uses the cache provider's default
			"cacheLastAccessTimeout" : "", // Cache last access timeout, in minutes
			"cacheProvider"          : "template", // The CacheBox provider to store the cached output in
			"cacheSuffix"            : "", // A static string or a closure( event ) evaluated per-request for the cache key suffix
			"cacheInclude"           : "*", // RC keys to include in the cache key, comma-delimited, "*" for all
			"cacheExclude"           : "", // RC keys to exclude from the cache key, comma-delimited
			"cacheFilter"            : "", // A closure( rc ):struct to fully customize which RC keys build the cache key
			"etag"                   : false, // Tier 1 HTTP caching: compute a strong ETag alongside the cached entry
			"etagWeak"               : false, // Compute the ETag above as a weak validator (W/"...") instead of strong
			"lastModified"           : false, // Tier 1 HTTP caching: stamp the cached entry with a Last-Modified time
			"cacheControl"           : "" // Cache-Control header value to send; defaults to a max-age derived from cacheTimeout when etag/lastModified is set
		};
	}

	/**
	 * Get the full set of keys that make up a registered route's canonical struct shape.
	 *
	 * Useful for route table introspection/tooling, and used to guard against addRoute()'s
	 * parameters drifting out of sync with this definition - a parameter missing here means
	 * that key is silently absent (not defaulted) from any route registered without explicitly
	 * passing it.
	 */
	array function getRouteDefinitionKeys(){
		return routeDefinitionShape().keyArray();
	}

	/**
	 * Initiate a new route registration.  Please note that you must finalize the registration by calling a terminator
	 * fluently.  Unless, you pass in a target which can be a response closure/lambda or an event string.
	 *
	 * <pre>
	 * // with terminator
	 * route( "/home" ).to( "main.index" )
	 * // with inline lambda
	 * route( "/home", function( event, rc, prc ){ return "hello"; }  )
	 * // with inline event
	 * route( "/home", "main.index" )
	 * // with inline event + name
	 * route( "/home", "main.index", "home" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 * @name    The name of the route, defaults to the the pattern
	 */
	function route(
		required pattern,
		target,
		name = arguments.pattern
	){
		// inline termination
		if ( !isNull( arguments.target ) ) {
			// process a with closure if not empty
			if ( !variables.withClosure.isEmpty() ) {
				processWith( arguments );
			}
			// route() does not declare domain directly, but group() can add it to the
			// arguments collection. Preserve it in the fluent route definition so it
			// reaches addRoute() below.
			if ( arguments.keyExists( "domain" ) ) {
				variables.thisRoute.domain = arguments.domain
			}
			// Prepare Routing Structure
			var args = {};
			// Simple => Event
			if ( isSimpleValue( arguments.target ) ) {
				args = {
					pattern : arguments.pattern,
					event   : arguments.target,
					domain  : variables.thisRoute.domain,
					verbs   : ( variables.thisRoute.keyExists( "verbs" ) ? variables.thisRoute.verbs : "" ),
					name    : arguments.name
				};
			}
			// Closure/Lambda => Response
			else {
				args = {
					pattern  : arguments.pattern,
					response : arguments.target,
					domain   : variables.thisRoute.domain,
					verbs    : ( variables.thisRoute.keyExists( "verbs" ) ? variables.thisRoute.verbs : "" ),
					name     : arguments.name
				};
			}

			// Inline terminator, finish it off!
			addRoute( argumentCollection = args );
			variables.thisRoute = initRouteDefinition();
			return this;
		} else {
			// process a with closure if not empty
			if ( !variables.withClosure.isEmpty() ) {
				processWith( arguments );
			}
			// Materialize a domain supplied by group() before a fluent terminator
			// registers variables.thisRoute.
			if ( arguments.keyExists( "domain" ) ) {
				variables.thisRoute.domain = arguments.domain
			}

			// Store data and continue
			variables.thisRoute.pattern = arguments.pattern;
			variables.thisRoute.name    = arguments.name;

			// Add a Handler in if it exists
			variables.thisRoute.handler = arguments.handler ?: "";

			return this;
		}
	}

	/**
	 * Register a route with GET restriction. Same as calling the following
	 * <pre>
	 * route( "/hello", "hello" ).withVerbs( "GET" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 */
	function get( required pattern, target ){
		variables.thisRoute.verbs = "GET";
		return route( argumentCollection = arguments );
	}

	/**
	 * Register a route with POST restriction. Same as calling the following
	 * <pre>
	 * route( "/hello", "hello" ).withVerbs( "POST" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 */
	function post( required pattern, target ){
		variables.thisRoute.verbs = "POST";
		return route( argumentCollection = arguments );
	}

	/**
	 * Register a route with PUT restriction. Same as calling the following
	 * <pre>
	 * route( "/hello", "hello" ).withVerbs( "PUT" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 */
	function put( required pattern, target ){
		variables.thisRoute.verbs = "PUT";
		return route( argumentCollection = arguments );
	}

	/**
	 * Register a route with DELETE restriction. Same as calling the following
	 * <pre>
	 * route( "/hello", "hello" ).withVerbs( "DELETE" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 */
	function delete( required pattern, target ){
		variables.thisRoute.verbs = "DELETE";
		return route( argumentCollection = arguments );
	}

	/**
	 * Register a route with PATHC restriction. Same as calling the following
	 * <pre>
	 * route( "/hello", "hello" ).withVerbs( "PATHC" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 */
	function patch( required pattern, target ){
		variables.thisRoute.verbs = "PATCH";
		return route( argumentCollection = arguments );
	}

	/**
	 * Register a route with OPTIONS restriction. Same as calling the following
	 * <pre>
	 * route( "/hello", "hello" ).withVerbs( "OPTIONS" )
	 * </pre>
	 *
	 * @pattern The pattern to register
	 * @target  A response closure/lambda or an event string to execute
	 */
	function options( required pattern, target ){
		variables.thisRoute.verbs = "OPTIONS";
		return route( argumentCollection = arguments );
	}

	/****************************************************************************************************************************/
	/* 													MODIFIERS																*/
	/****************************************************************************************************************************/

	/**
	 * Attach route-scoped middleware. Middleware runs at a ColdBox interception point (`preProcess`
	 * by default, or `postProcess`), but only for requests that matched this route - it is
	 * <code>InterceptorState</code>'s point-based dispatch, scoped to one route instead of the whole app.
	 *
	 * A target can be:
	 * - A closure/lambda: `function( event, rc, prc ){ ... }`
	 * - A WireBox ID: resolved via `getInstance()` on every request, so it respects whatever scope
	 *   (singleton, prototype, etc) the mapping was registered with.
	 * - Any object, WireBox-managed or not, that has a method named after the point (`preProcess()`/
	 *   `postProcess()`) - the same duck-typed convention ColdBox interceptors themselves already use.
	 *   No base class or interface is required.
	 *
	 * Returning `true` from a target short-circuits the remaining middleware for this route at this
	 * point - it does not, by itself, skip the handler or the render. To actually stop the request,
	 * call `event.relocate()`, `event.renderData().noExecution()`, `event.etag()`, etc, exactly as you
	 * would from any other preProcess/postProcess interceptor.
	 *
	 * A target may also be the name of a bundle registered via `middlewareGroup()` - it expands to
	 * that bundle's own targets in place, at this call's point unless a member declares its own.
	 * The group must already be registered when this runs, since expansion happens immediately -
	 * referencing one too early silently treats the name as a literal target instead of expanding it.
	 *
	 * <pre>
	 * // inline closure
	 * route( "/admin/:action" ).middleware( function( event, rc, prc ){
	 *     if ( !auth.isLoggedIn() ) {
	 *         event.relocate( "login" );
	 *         return true;
	 *     }
	 * } ).toHandler( "admin" );
	 *
	 * // a WireBox ID, or any class with a preProcess()/postProcess() method
	 * route( "/api/reports" ).middleware( "AuditLog", "postProcess" ).to( "reports.index" );
	 *
	 * // multiple targets in one call, all on the same point
	 * route( "/api/orders" ).middleware( [ "RateLimiter", "RequireApiKey" ] ).toHandler( "orders" );
	 *
	 * // a name registered via middlewareGroup() - expands to that bundle's targets
	 * route( "/api/orders" ).middleware( "api" ).toHandler( "orders" );
	 * </pre>
	 *
	 * @target A closure/lambda, a WireBox ID, an object instance, a `middlewareGroup()` name, or an array of any mix of those.
	 * @point  The interception point to run this middleware at. Defaults to `preProcess`.
	 */
	function middleware( required any target, string point = "preProcess" ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}

		variables.thisRoute.middleware.append(
			normalizeMiddlewareEntries( arguments.target, arguments.point ),
			true
		);

		return this;
	}

	/**
	 * Register a named, reusable bundle of middleware that can be referenced by name from
	 * `.middleware()` or a `group( { middleware : [ ... ] } )` call, instead of repeating the same
	 * target list at every call site - the same role Laravel's `$middlewareGroups` plays.
	 *
	 * Groups are flat: an entry may not itself be the name of another group - a bundle is always a
	 * concrete list of closures/WireBox IDs/objects, never a pointer to another bundle.
	 *
	 * Register a group before any `.middleware()`/`group()` call that references it by name - name
	 * resolution happens immediately, at registration time, not lazily at request time. A name that
	 * doesn't match a registered group yet is silently treated as a literal target (e.g. a WireBox ID)
	 * instead of being expanded, so referencing a group too early fails quietly rather than throwing.
	 *
	 * <pre>
	 * middlewareGroup( "api", [ "RequireApiKey", "RateLimiter" ] );
	 *
	 * route( "/orders" ).middleware( "api" ).toHandler( "orders" );
	 *
	 * group( { pattern : "/api", middleware : [ "api" ] }, function(){
	 *     route( "/users" ).toHandler( "users" );
	 * } );
	 * </pre>
	 *
	 * @name       The group name, referenced later as a middleware target.
	 * @middleware The middleware targets in this group - the same values `.middleware()` accepts.
	 * @point      The interception point for any member that doesn't declare its own via `{ target, point }`.
	 */
	function middlewareGroup(
		required string name,
		required any middleware,
		string point = "preProcess"
	){
		variables.middlewareGroups[ arguments.name ] = normalizeMiddlewareEntries(
			arguments.middleware,
			arguments.point
		);
		return this;
	}

	/**
	 * Register a single piece of middleware under a name, so it can be referenced by that name from
	 * `.middleware()`, `group( { middleware : [ name ] } )` and `.withoutMiddleware( name )` instead of
	 * repeating the closure, lambda or WireBox ID at every call site.
	 *
	 * This is sugar over `middlewareGroup()`: the name is stored as a one-member bundle in the same
	 * namespace, so everything that works with a group name works with a registered name, and there is
	 * no separate resolution step. The registry is scoped to this router instance. Modules should
	 * register their middleware as WireBox mappings and reference them by WireBox ID instead.
	 *
	 * Register a name before any `.middleware()`/`group()` call that references it, exactly like
	 * `middlewareGroup()`: name resolution happens immediately, not at request time. A name that is not
	 * registered yet is silently treated as a literal WireBox ID.
	 *
	 * Registering a name that is already taken, either by another `registerMiddleware()` call or by a
	 * `middlewareGroup()`, throws a `Router.DuplicateMiddleware` exception unless `force` is true, in
	 * which case the new target replaces the old one. Routes that already referenced the old definition
	 * keep it, since expansion happened when they were declared.
	 *
	 * Two call forms are supported. In the single form the first argument is the name and `target` is
	 * required. In the bulk form the first argument is a struct of `name : target` pairs, `target` is
	 * ignored, and `point` and `force` apply to every entry. A bulk call is all or nothing: if any name
	 * is a duplicate nothing is registered.
	 *
	 * <pre>
	 * // single form, with a lambda
	 * registerMiddleware( "OnlyJson", ( event, rc, prc ) => {
	 *     if ( !event.isAjax() ) {
	 *         event.renderData( type = "json", data = { "error" : "JSON only" }, statusCode = 406 ).noExecution();
	 *     }
	 * } );
	 *
	 * // a WireBox ID, or an object with a preProcess()/postProcess() method, as the target
	 * registerMiddleware( "auth", "Authenticated@cbsecurity" );
	 *
	 * // run after the handler instead of before it
	 * registerMiddleware( "AuditLog", "AuditLog", "postProcess" );
	 *
	 * // bulk form, overwriting anything already registered under those names. CFML cannot mix
	 * // positional and named arguments, so name every argument when you pass force.
	 * registerMiddleware( name = { auth : "Authenticated@cbsecurity", onlyJson : jsonClosure }, force = true );
	 *
	 * route( "/admin" ).middleware( "auth" ).toHandler( "admin" );
	 *
	 * group( { pattern : "/api", middleware : [ "OnlyJson" ] }, function(){
	 *     route( "/health" ).withoutMiddleware( "OnlyJson" ).toHandler( "health" );
	 * } );
	 * </pre>
	 *
	 * @name   The middleware name, or a struct of `name : target` pairs to register several at once.
	 * @target A closure/lambda, an object instance or a WireBox ID. Required in the single form, ignored in the bulk form.
	 * @point  The interception point, `preProcess` (default) or `postProcess`.
	 * @force  Overwrite a name that is already registered instead of throwing.
	 *
	 * @return The router, for chaining.
	 *
	 * @throws Router.DuplicateMiddleware When a name is already registered as middleware or as a middlewareGroup and `force` is false.
	 * @throws Router.InvalidMiddleware   When a name is empty or not a string, or a single-form `target` is missing or empty.
	 */
	function registerMiddleware(
		required any name,
		any target,
		string point  = "preProcess",
		boolean force = false
	){
		var registrations = {};

		// A closure, lambda or component instance is never the bulk form (see isPlainStruct())
		if ( isPlainStruct( arguments.name ) ) {
			registrations = arguments.name;
		} else {
			if ( !isSimpleValue( arguments.name ) || !len( trim( arguments.name ) ) ) {
				throw(
					type    = "Router.InvalidMiddleware",
					message = "registerMiddleware() requires the name to be a non-empty string or a struct of name : target pairs."
				);
			}
			if ( !arguments.keyExists( "target" ) ) {
				throw(
					type    = "Router.InvalidMiddleware",
					message = "registerMiddleware() requires a target for the middleware named [#arguments.name#]."
				);
			}
			registrations[ arguments.name ] = arguments.target;
		}

		// Validate everything first so a bulk call never half-registers
		for ( var middlewareName in registrations ) {
			if ( !len( trim( middlewareName ) ) ) {
				throw(
					type    = "Router.InvalidMiddleware",
					message = "registerMiddleware() requires every name to be a non-empty string."
				);
			}
			if (
				isNull( registrations[ middlewareName ] ) || (
					isSimpleValue( registrations[ middlewareName ] ) && !len(
						trim( registrations[ middlewareName ] )
					)
				)
			) {
				throw(
					type    = "Router.InvalidMiddleware",
					message = "registerMiddleware() requires a target for the middleware named [#middlewareName#]."
				);
			}
			if ( !arguments.force && variables.middlewareGroups.keyExists( middlewareName ) ) {
				throw(
					type    = "Router.DuplicateMiddleware",
					message = "The middleware name [#middlewareName#] is already registered as middleware or as a middlewareGroup. Pass force = true to overwrite it."
				);
			}
		}

		for ( var middlewareName in registrations ) {
			// Drop any old definition first so a forced overwrite never expands it into the new one
			variables.middlewareGroups.delete( middlewareName );
			variables.middlewareGroups[ middlewareName ] = normalizeMiddlewareEntries(
				registrations[ middlewareName ],
				arguments.point
			);
		}

		return this;
	}

	/**
	 * Exclude middleware this route would otherwise inherit - most commonly from an enclosing
	 * `group()` - from running for this specific route. Mirrors Laravel's `Route::withoutMiddleware()`.
	 *
	 * Matches by the same name used to attach the middleware: a WireBox ID, or the name of a
	 * `middlewareGroup()` - excluding a group name drops every member it expanded to, not just a
	 * same-named single target. Pass `"*"` to strip all middleware, inherited or this route's own.
	 *
	 * Closures and object instances have no name to match, so they can only be kept off a route by
	 * not attaching them in the first place - the same limitation Laravel has for anonymous middleware.
	 *
	 * <pre>
	 * middlewareGroup( "api", [ "RequireApiKey", "RateLimiter" ] );
	 *
	 * group( { pattern : "/api", middleware : [ "api" ] }, function(){
	 *     route( "/users" ).toHandler( "users" );                              // runs "api"
	 *     route( "/health" ).withoutMiddleware( "api" ).toHandler( "health" ); // opts out
	 * } );
	 * </pre>
	 *
	 * @target A middleware target name, a `middlewareGroup()` name, `"*"` for all, or an array of any mix.
	 */
	function withoutMiddleware( required any target ){
		var targets = isArray( arguments.target ) ? arguments.target : [ arguments.target ];
		variables.thisRoute.withoutMiddleware.append( targets, true );
		return this;
	}

	/**
	 * Cache this route's output - the route-level equivalent of a handler action's `cache="true"`
	 * annotation, declared where the URL is declared instead of on the handler. When a route opts
	 * in here, its rules take full precedence over that handler's own cache annotations for any
	 * request matching this route: the handler's `cache`/`cacheTimeout`/etc are ignored entirely,
	 * which lets two different routes pointing at the same event carry two different cache
	 * policies - something a handler annotation alone can never do, since it's shared by every
	 * route that reaches that action.
	 *
	 * Reuses the exact same CacheBox-backed Event Caching machinery a handler annotation drives:
	 * same cache providers, same conditional-GET Tier 1 layer (`etag`/`etagWeak`/`lastModified`/
	 * `cacheControl`), same `cacheInclude`/`cacheExclude`/`cacheFilter` request-collection scoping.
	 * See `docs/specs/http-caching.md` for the Tier 1 conditional-GET contract these four params opt into.
	 *
	 * <pre>
	 * // cache for 60 minutes, default RC-based key
	 * route( "/api/products" ).withCache( timeout = 60 ).to( "products.index" );
	 *
	 * // add conditional-GET support - a client with a matching ETag gets a 304, no body
	 * route( "/api/products/:id" ).withCache( timeout = 60, etag = true ).to( "products.show" );
	 *
	 * // scope the cache key to just :id, ignoring any other querystring noise
	 * route( "/api/products/:id" ).withCache( timeout = 60, cacheInclude = "id" ).to( "products.show" );
	 *
	 * // per-request dynamic suffix, e.g. multi-tenant isolation
	 * route( "/api/products" ).withCache( suffix = ( event ) => event.getValue( "tenant", "" ) ).to( "products.index" );
	 * </pre>
	 *
	 * @timeout           Cache timeout, in minutes. Blank uses the cache provider's default.
	 * @lastAccessTimeout Cache last access timeout, in minutes.
	 * @provider          The CacheBox provider to store the cached output in. Defaults to `template`.
	 * @suffix            A static string, or a closure/lambda `function( event )` evaluated fresh on every request, appended to the cache key.
	 * @cacheInclude      RC keys to include in the cache key, comma-delimited. Defaults to `*` (all).
	 * @cacheExclude      RC keys to exclude from the cache key, comma-delimited.
	 * @cacheFilter       A closure/lambda `function( rc ):struct` to fully customize which RC keys build the cache key, in place of `cacheInclude`/`cacheExclude`.
	 * @etag              Tier 1 HTTP caching: compute an ETag alongside the cached entry so a matching `If-None-Match` gets a 304 with no body.
	 * @etagWeak          Compute the ETag above as a weak validator (`W/"..."`) instead of strong.
	 * @lastModified      Tier 1 HTTP caching: stamp the cached entry with a Last-Modified time so a matching `If-Modified-Since` gets a 304.
	 * @cacheControl      `Cache-Control` header value to send. Defaults to a `max-age` derived from `timeout` when `etag`/`lastModified` is set and no explicit value is given.
	 */
	function withCache(
		any timeout           = "",
		any lastAccessTimeout = "",
		string provider       = "template",
		any suffix            = "",
		string cacheInclude   = "*",
		string cacheExclude   = "",
		any cacheFilter       = "",
		boolean etag          = false,
		boolean etagWeak      = false,
		boolean lastModified  = false,
		string cacheControl   = ""
	){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}

		variables.thisRoute.cache                  = true;
		variables.thisRoute.cacheTimeout           = arguments.timeout;
		variables.thisRoute.cacheLastAccessTimeout = arguments.lastAccessTimeout;
		variables.thisRoute.cacheProvider          = arguments.provider;
		variables.thisRoute.cacheSuffix            = arguments.suffix;
		variables.thisRoute.cacheInclude           = arguments.cacheInclude;
		variables.thisRoute.cacheExclude           = arguments.cacheExclude;
		variables.thisRoute.cacheFilter            = arguments.cacheFilter;
		variables.thisRoute.etag                   = arguments.etag;
		variables.thisRoute.etagWeak               = arguments.etagWeak;
		variables.thisRoute.lastModified           = arguments.lastModified;
		variables.thisRoute.cacheControl           = arguments.cacheControl;

		return this;
	}

	/**
	 * True only for a real struct. Closures, lambdas and component instances answer true to `isStruct()`
	 * on some engines, so they are ruled out explicitly before anything calls struct methods on them.
	 *
	 * @value The value to test.
	 */
	private boolean function isPlainStruct( required any value ){
		return isStruct( arguments.value ) &&
		!isObject( arguments.value ) &&
		!isClosure( arguments.value ) &&
		!isCustomFunction( arguments.value );
	}

	/**
	 * Normalize a mixed set of middleware targets - closures, WireBox IDs, object instances,
	 * `{ target, point }` structs, or the name of a previously registered `middlewareGroup()` - into
	 * the canonical `{ target, point, group }` entry shape `addRoute()` and `runRouteMiddleware()`
	 * expect. A name that resolves to a registered group expands to that group's own entries, each
	 * tagged with the group name it came from so `withoutMiddleware()` can exclude the whole bundle
	 * later without knowing its individual members.
	 *
	 * Groups are flat - a group's own members are never expanded again here - so there's no risk of
	 * a group indirectly referencing itself.
	 *
	 * @entries      A single target, or an array of any mix of the above.
	 * @defaultPoint The interception point to use for any entry that doesn't declare its own.
	 */
	private array function normalizeMiddlewareEntries( required any entries, string defaultPoint = "preProcess" ){
		var rawEntries = isArray( arguments.entries ) ? arguments.entries : [ arguments.entries ];
		var normalized = [];

		for ( var entry in rawEntries ) {
			var target = entry;
			var point  = arguments.defaultPoint;

			if ( isPlainStruct( entry ) && entry.keyExists( "target" ) ) {
				target = entry.target;
				point  = entry.keyExists( "point" ) ? entry.point : arguments.defaultPoint;
			}

			// A name that matches a registered middleware group expands to that group's members,
			// each tagged with the group name so withoutMiddleware() can exclude it as a whole.
			if ( isSimpleValue( target ) && variables.middlewareGroups.keyExists( target ) ) {
				for ( var groupEntry in variables.middlewareGroups[ target ] ) {
					normalized.append( {
						"target" : groupEntry.target,
						"point"  : groupEntry.point,
						"group"  : target
					} );
				}
				continue;
			}

			normalized.append( { "target" : target, "point" : point } );
		}

		return normalized;
	}

	/**
	 * Add a header to a route
	 * <pre>
	 * route( "hello", "main.index" ).header( "name", "hello" )
	 * </pre>
	 *
	 * @name      The header name
	 * @value     The header value
	 * @overwrite Overwrite if already defined
	 */
	function header(
		required name,
		required value,
		boolean overwrite = true
	){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}

		variables.thisRoute.headers.insert(
			arguments.name,
			arguments.value,
			arguments.overwrite
		);
		return this;
	}

	/**
	 * Appends a collection of header name-values to a pattern
	 * <pre>
	 * route( "hello" ).headers( { ... } ).to( "main.index" )
	 * </pre>
	 *
	 * @map       The structure of headers to issue
	 * @overwrite Overwrite the elements
	 */
	function headers( required map, boolean overwrite = true ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.headers.append( arguments.map, arguments.overwrite );
		return this;
	}

	/**
	 * Appends a collection of metadata name-values to a pattern
	 * <pre>
	 * route( "hello" ).meta( { secure : true, perms : [] } ).to( "main.index" )
	 * </pre>
	 *
	 * @map       The structure of metadata to store within the route
	 * @overwrite Overwrite the elements
	 */
	function meta( required map, boolean overwrite = true ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.meta.append( arguments.map, arguments.overwrite );
		return this;
	}

	/**
	 * Registers the route as a named route
	 * <pre>
	 * route( "hello", "main.index" ).as( "main" )
	 * </pre>
	 *
	 * @name The name to use for the route
	 */
	function as( required name ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.name = arguments.name;
		return this;
	}

	/**
	 * Register a request collection name-value pair if the route matches
	 * <pre>
	 * route( "hello", "main.index" ).rc( "private", true )
	 * </pre>
	 *
	 * @name      The key name
	 * @value     The value
	 * @overwrite Overwrite the value
	 */
	function rc(
		required name,
		required value,
		boolean overwrite = true
	){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.rc.insert(
			arguments.name,
			arguments.value,
			arguments.overwrite
		);
		return this;
	}

	/**
	 * Appends a collection of name-values to the RC if the route matches
	 * <pre>
	 * route( "hello", "main.index" ).rcAppend( { ... } )
	 * </pre>
	 *
	 * @map       The structure to append
	 * @overwrite Overwrite elements, default behavior
	 */
	function rcAppend( required map, boolean overwrite = true ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.rc.append( arguments.map, arguments.overwrite );
		return this;
	}

	/**
	 * Register a private request collection name-value pair if the route matches
	 * <pre>
	 * route( "hello", "main.index" ).prc( "private", true )
	 * </pre>
	 *
	 * @name      The key name
	 * @value     The value
	 * @overwrite Overwrite the value
	 */
	function prc(
		required name,
		required value,
		boolean overwrite = true
	){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.prc.insert(
			arguments.name,
			arguments.value,
			arguments.overwrite
		);
		return this;
	}

	/**
	 * Appends a collection of name-values to the PRC if the route matches
	 * <pre>
	 * route( "hello", "main.index" ).prcAppend( { ... } )
	 * </pre>
	 *
	 * @map       The structure to append
	 * @overwrite Overwrite elements, default behavior
	 */
	function prcAppend( required map, boolean overwrite = true ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.prc.append( arguments.map, arguments.overwrite );
		return this;
	}

	/**
	 * Register a struct of constraints for the route
	 * <pre>
	 * route( "hello", "main.index" ).constraints( { ... } )
	 * </pre>
	 *
	 * @map A structure of regex constraint overrides for variable placeholders. The key is the name of the variable, the value is the regex to try to match.
	 */
	function constraints( required map ){
		variables.thisRoute.constraints = arguments.map;
		return this;
	}

	/**
	 * Registers a pattern into a specific handler for execution. The handler string can include dot notations for folder paths or even
	 * a module `:` designator. Usually this is called if you want to delegate a route to a specific action terminator `toAction()`.
	 * This action can be a single action or a struct of HTTP Verbs to action maps. Please note that this is NOT the same as using
	 * the `toHandler()` terminator, which terminates the route addition to a specific handler.
	 * <br>
	 * Please see examples below:
	 * <pre>
	 * route( "api/user" ).withHandler( "User" ).toAction( { get : "index", delete : "delete" } );
	 * route( "api/user/details" ).withHandler( "User" ).toAction( "details" );
	 * </pre>
	 *
	 * @handler The handler syntax
	 */
	function withHandler( required handler ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.handler = arguments.handler;
		return this;
	}

	/**
	 * Registers a pattern into a specific action for execution. The action string can be a single action or a struct of
	 * HTTP Verb to actions map. Usually this is called to keep track of actions throughout a route definition and then follow
	 * it with a handler terminator or the global terminator: `end()`
	 * <br>
	 * Please see examples below:
	 * <pre>
	 * route( "api/user" ).\withAction( { get : "index", delete : "delete" } ).toHandler( "User" );
	 * route( "api/user/details" ).withAction( "details" ).toHandler( "User" );
	 * route( "api/:handler" ).withAction( "index" ).end();
	 * </pre>
	 *
	 * @action The action string or the action struct of HTTP verbs matching an action
	 */
	function withAction( required action ){
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.action = arguments.action;
		return this;
	}

	/**
	 * Registers a pattern into a specific module routing table
	 * <pre>
	 * route( "hello", "main.index" ).withModule( "explorer" )
	 * </pre>
	 *
	 * @name The module name
	 */
	function withModule( required name ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.module = arguments.name;
		return this;
	}

	/**
	 * Registers a pattern into a specific Namespace routing table
	 * <pre>
	 * route( "hello", "main.index" ).withNamespace( "myAPI" )
	 * </pre>
	 *
	 * @name The namespace name
	 */
	function withNamespace( required name ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.namespace = arguments.name;
		return this;
	}

	/**
	 * Forces SSL on the route
	 * <pre>
	 * route( "hello", "main.index" ).withSSL()
	 * </pre>
	 */
	function withSSL(){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.ssl = true;
		return this;
	}

	/**
	 * Registers a closure/lambda that will be called once the route matches to verify if we can proceed and execute its terminators.
	 * The closure/lambda must return boolean
	 * <pre>
	 * route( "hello", "main.index" ).withCondition( () => return false )
	 * </pre>
	 *
	 * @condition closure or lambda
	 */
	function withCondition( required condition ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.condition = arguments.condition;
		return this;
	}

	/**
	 * Registers a pattern that must exist under a domain pattern
	 * <pre>
	 * route( "hello", "main.index" ).withDomain( ":username.forgebox.dev" )
	 * </pre>
	 *
	 * @domain The domain construct
	 */
	function withDomain( required domain ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.domain = arguments.domain;
		return this;
	}

	/**
	 * Turn package resolver on/off
	 * <pre>
	 * route( "hello", "main.index" ).packageResolver( false );
	 * </pre>
	 *
	 * @toggle The boolean toggle
	 */
	function packageResolver( required boolean toggle ){
		variables.thisRoute.packageResolver = arguments.toggle;
		return this;
	}

	/**
	 * Turns on/off the value pair translator from extra metadata in a URL
	 * <pre>
	 * route( "hello", "main.index" ).valuePairTranslation( false );
	 * </pre>
	 *
	 * @toggle The boolean toggle
	 */
	function valuePairTranslation( required boolean toggle ){
		variables.thisRoute.valuePairTranslation = arguments.toggle;
		return this;
	}

	/**
	 * Allow or disallow a client-supplied `url.event`/`form.event` to select the event to run
	 * when no route matches the request. Call this from your `Router.configure()`.
	 * <pre>
	 * // Only a matched route (or the configured default event) may select the event; an
	 * // unrouted ?event= or event form field is ignored.
	 * allowEventOverrides( false );
	 * </pre>
	 *
	 * @allow The boolean toggle. Defaults to true, ColdBox's historical behavior.
	 */
	function allowEventOverrides( boolean allow = true ){
		variables.canOverrideEvent = arguments.allow;
		return this;
	}

	/**
	 * Whether a client-supplied `url.event`/`form.event` may select the event to run when no
	 * route matches the request. See `allowEventOverrides()` above.
	 */
	boolean function getAllowEventOverrides(){
		return variables.canOverrideEvent;
	}

	/**
	 * Prepends the route to the routing table. By default all routes are appended.
	 * <pre>
	 * route( "hello", "main.index" ).prepend();
	 * </pre>
	 */
	function prepend(){
		variables.thisRoute.append = false;
		return this;
	}

	/**
	 * Appends the route to the routing table. By default all routes are appended.
	 * <pre>
	 * route( "hello", "main.index" ).append();
	 * </pre>
	 */
	function append(){
		variables.thisRoute.append = true;
		return this;
	}

	/**
	 * Restricts the route to specific HTTP Verbs. Just pass a list of allowed verbs
	 * <pre>
	 * route( "hello", "main.index" ).withVerbs( "GET,POST,PUT" );
	 * </pre>
	 *
	 * @verbs The list of HTTP Verbs
	 */
	function withVerbs( required verbs ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		variables.thisRoute.verbs = arguments.verbs;
		return this;
	}

	/****************************************************************************************************************************/
	/* 													TERMINATORS																*/
	/****************************************************************************************************************************/

	/**
	 * This is a global route definition terminator. It will grab whatever the fluent API collected and create a route from it.
	 * <pre>
	 * route( "hello" ).withHandler( "luis" ).withAction( "hello" ).end();
	 * </pre>
	 */
	function end(){
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Send a route to a view/layout combo
	 * <pre>
	 * route( "hello", "main.index" ).toView( "hello" );
	 * route( "hello", "main.index" ).toView( view="hello", layout="rest" );
	 * route( "hello", "main.index" ).toView( view="hello", noLayout=true );
	 * </pre>
	 *
	 * @view         The view to render
	 * @layout       The layout to use or default one
	 * @noLayout     Use only the view or attach the layout
	 * @viewModule   The module the view comes from
	 * @layoutModule The module the layout comes from
	 */
	function toView(
		required view,
		layout           = "",
		boolean noLayout = false,
		viewModule       = "",
		layoutModule     = ""
	){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Construct Arguments
		variables.thisRoute.append(
			{
				view         : arguments.view,
				layout       : arguments.layout,
				viewNoLayout : arguments.nolayout,
				viewModule   : arguments.viewModule,
				layoutModule : arguments.layoutModule
			},
			true
		);
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Redirects to a route or full HTTP URL if the pattern matched
	 * <pre>
	 * route( "old" ).toRedirect( "/api/new" );
	 * route( "old" ).toRedirect( "/api/new", 302 );
	 * route( "old" ).toRedirect( "https://www.ortussolutions.com");
	 * route( "/users/:id" ).toRedirect( function( route, params, event ){
	 * 	return "/api/users/#params.id#";
	 * })
	 * </pre>
	 *
	 * @target     The target URI
	 * @statusCode The statusCode to use, defaults to 301
	 */
	function toRedirect( required target, statusCode = 301 ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Construct arguments
		variables.thisRoute.append(
			{
				redirect   : arguments.target,
				statusCode : arguments.statusCode
			},
			true
		);
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Terminates the route to execute an event
	 * <pre>
	 * route( "old" ).to( "main.index" );
	 * route( "old" ).to( "main" );
	 * route( "old" ).to( "api:main.index" );
	 * </pre>
	 *
	 * @event The event to execute
	 */
	function to( required event ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Store event
		variables.thisRoute.event = arguments.event;
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Terminates the route to execute a specific handler. Usually this will be done if the action is coming via the URL as a `:action` placeholder
	 * or you want the default `index` action to execute.
	 * <pre>
	 * route( "about/:action" ).toHandler( "static" )
	 * route( "users/:action?" ).toHandler( "users" )
	 * </pre>
	 *
	 * @handler The handler to send this route to for processing
	 */
	function toHandler( required handler ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Store handler
		variables.thisRoute.handler = arguments.handler;
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Terminates the route to execute a specific action or action struct. Usually the handler has already been defined beforehand.
	 * <pre>
	 * route( "about/:handler" ).toAction( "index" )
	 * route( "/api/v1/users" ).withHandler( "users" ).toAction( { GET : "index", POST : "save" } )
	 * </pre>
	 *
	 * @action The action string or the action struct of HTTP verbs matching an action
	 */
	function toAction( required action ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Store action
		variables.thisRoute.action = arguments.action;
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Terminates the route to execute a response closure with optional status codes and texts
	 * <pre>
	 * route( "old" ).toResponse( ( event, rc, prc ) => {
	 * 	...
	 *  return "html/data"
	 * } );
	 * </pre>
	 *
	 * @body       The body of the response a lambda or closure
	 * @statusCode The status code to use, defaults to 200
	 *
	 * @throws InvalidArgumentException
	 */
	function toResponse( required body, numeric statusCode = 200 ){
		// Arg Check
		if ( !isClosure( arguments.body ) && !isCustomFunction( arguments.body ) && !isSimpleValue( arguments.body ) ) {
			throw(
				type   : "InvalidArgumentException",
				message: "The 'body' argument is not of type closure or string"
			);
		}
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Construct arguments
		variables.thisRoute.append(
			{
				response   : arguments.body,
				statusCode : arguments.statusCode
			},
			true
		);
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Terminate the route by streaming a Server-Sent Events response. BoxLang only.
	 *
	 * Use this for endpoints that only ever stream. For a resource that has both a JSON and a
	 * streaming representation, prefer content negotiation: leave the route pointing at a
	 * handler and branch on `event.wantsSSE()` inside the action.
	 *
	 * <pre>
	 * route( "/events/heartbeat" ).toSSE( ( event, rc, prc, emitter ) => {
	 *     while( emitter.isOpen() ){
	 *         emitter.send( { "ts" : now() }, "heartbeat" )
	 *         sleep( 5000 )
	 *     }
	 * } );
	 * </pre>
	 *
	 * @callback A closure/lambda receiving ( event, rc, prc, emitter )
	 *
	 * @return Router
	 *
	 * @throws InvalidArgumentException If the callback is not a closure or lambda
	 * @throws SSENotSupportedException If BoxLang is not the active runtime
	 */
	function toSSE( required callback ){
		// Guard at route registration time so misconfigurations surface on startup.
		// Note this only requires BoxLang, unlike toAi()/toMCP() which also need the bxai module.
		ensureSSESupport();

		// Arg Check
		if ( !isClosure( arguments.callback ) && !isCustomFunction( arguments.callback ) ) {
			throw(
				type   : "InvalidArgumentException",
				message: "The 'callback' argument is not of type closure or lambda"
			);
		}
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Construct arguments
		variables.thisRoute.append( { sse : true, sseCallback : arguments.callback }, true );
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Verifies that BoxLang is the active runtime so Server-Sent Events can stream.
	 *
	 * Deliberately narrower than ensureBoxLang(): the `SSE()` BIF is core BoxLang, so streaming
	 * must not inherit toAi()'s dependency on the bxai module.
	 *
	 * @throws SSENotSupportedException If BoxLang is not the active runtime
	 */
	private function ensureSSESupport(){
		if ( !server.keyExists( "boxlang" ) ) {
			throw(
				type   : "SSENotSupportedException",
				message: "Server-Sent Events require BoxLang.",
				detail : "toSSE() is a BoxLang only feature."
			);
		}
		return this;
	}

	/**
	 * The global Server-Sent Events settings, falling back to framework defaults.
	 *
	 * Defaulted rather than looked up bare so a router built outside a fully configured
	 * application - a mocked router in a test, for instance - does not blow up on a missing setting.
	 */
	private struct function getSSEDefaults(){
		return variables.controller.getSetting( "sse", { "keepAliveInterval" : 30000, "retry" : 0, "cors" : "*" } );
	}

	/**
	 * Terminate the route to be the entry point for module routing
	 * <pre>
	 * route( "/api/v1" ).toModuleRouting( "API" );
	 * </pre>
	 *
	 * @module The module to send the route to
	 */
	function toModuleRouting( required module ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Construct arguments
		variables.thisRoute.append( { moduleRouting : arguments.module }, true );
		// register the route
		addRoute( argumentCollection = variables.thisRoute );
		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Terminate the route to be the entry point for namespace routing
	 * <pre>
	 * route( "/api/v1" ).toNamespaceRouting( "API" );
	 * </pre>
	 *
	 * @namespace The namespace to send the route to
	 */
	function toNamespaceRouting( required namespace ){
		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments );
		}
		// Register route to namespace
		addNamespace( pattern = variables.thisRoute.pattern, namespace = arguments.namespace );

		// reinit
		variables.thisRoute = initRouteDefinition();
		return this;
	}

	/**
	 * Verifies that BoxLang is the active runtime and that the bxai module is installed.
	 * Used as a guard by toAi(), toMCP() and toAiGateway() at route-registration time so
	 * misconfigurations are caught on startup rather than at request time.
	 *
	 * @throws BoxLangRequiredException If BoxLang is not the active runtime
	 * @throws ModuleNotFoundException  If the bxai module is not installed
	 */
	private function ensureBoxLang(){
		if ( !server.keyExists( "boxlang" ) ) {
			throw(
				type   : "BoxLangRequiredException",
				message: "BoxLang is required for AI routing. toAi(), toMCP() and toAiGateway() are BoxLang-only features."
			);
		}

		if ( !getModuleList().keyArray().findNoCase( "bxai" ) ) {
			throw(
				type   : "ModuleNotFoundException",
				message: "The BoxLang AI module (bxai) is required for AI routing. Install it via: box install bxai"
			);
		}
	}

	/**
	 * Terminates the route by registering a family of standardized sub-routes that expose
	 * an IAiRunnable as a REST API
	 *
	 * Given a base pattern (e.g. "/api/chat"), the following sub-routes are registered automatically:
	 *
	 *   POST {pattern}/invoke  → runnable.run( input, params, options )  [sync JSON]
	 *   POST {pattern}/stream  → runnable.stream( onChunk, input, ... )  [SSE via BoxLang SSE() BIF]
	 *   POST {pattern}/batch   → run() for each item in inputs[]         [JSON array]
	 *   GET  {pattern}/info    → brief metadata about the runnable       [JSON]
	 *
	 * The runnable must implement IAiRunnable (from bxai):
	 *   any  function run( any input={}, struct params={}, struct options={} )
	 *   void function stream( function onChunk, any input={}, struct params={}, struct options={} )
	 *
	 * Any route modifiers already set (withCondition, withDomain, withSSL, etc.) are inherited
	 * by every sub-route.
	 *
	 * <pre>
	 * // Using WireBox ID — resolved lazily at request time
	 * route( "/api/chat" ).toAi( "ChatRunnable" );
	 *
	 * // Using a direct instance
	 * route( "/api/embeddings" ).toAi( getInstance( "EmbeddingRunnable" ) );
	 *
	 * // With a shared condition on all sub-routes
	 * route( "/api/chat" )
	 *     .withCondition( ( route, params, event ) => event.isAuthenticated() )
	 *     .toAi( "ChatRunnable" );
	 * </pre>
	 *
	 * ### Conversational context (invoke/stream/batch)
	 *
	 * Alongside `input`/`params`/`options`, the request body may carry `userId`, `conversationId`,
	 * and `threadId`. Whatever's resolved is merged into `options` before the runnable is called
	 * (`options.userId`, `options.conversationId`, `options.threadId`), and `threadId` is always
	 * echoed back to the caller - as `threadId` on the JSON response (invoke/batch) and as an
	 * `X-Thread-Id` response header on all three, plus a leading `thread` SSE frame on stream (since
	 * EventSource clients can't read response headers):
	 *
	 * - `userId` - defaults to `Controller.getUserSessionIdentifier()` if not supplied
	 * - `conversationId` - passed through only if supplied; no default is generated
	 * - `threadId` - passed through if supplied, otherwise a new one is minted - always present in
	 *   the response so a follow-up call can continue the same thread
	 *
	 * <pre>
	 * // POST /api/chat/invoke  { "input": "hi", "threadId": "t-123" }
	 * // → runnable.run( "hi", {}, { userId: "<session id>", threadId: "t-123" } )
	 * // → { "output": ..., "success": true, "threadId": "t-123" }
	 * </pre>
	 *
	 * @runnable A WireBox ID string or a live IAiRunnable instance
	 *
	 * @return Router instance for chaining
	 *
	 * @throws BoxLangRequiredException If BoxLang is not the active runtime
	 * @throws ModuleNotFoundException  If the bxai module is not installed
	 * @throws InvalidArgumentException If runnable is not a string or object
	 */
	function toAi( required runnable ){
		// Guard: BoxLang + bxai must be present at route-registration time
		ensureBoxLang()

		// Validate argument type
		if (
			( !isSimpleValue( arguments.runnable ) && !isObject( arguments.runnable ) ) ||
			isNumeric( arguments.runnable )
		) {
			throw(
				type   : "InvalidArgumentException",
				message: "The 'runnable' argument must be a WireBox ID string or an IAiRunnable instance"
			)
		}

		// Capture base path and route name from the current fluent state,
		// exactly as resources() does — then build each sub-route as its own
		// explicit routeArgs struct and call addRoute() directly.
		var basePath = variables.thisRoute.pattern
		var baseName = len( variables.thisRoute.name ) ? variables.thisRoute.name : basePath

		// Shared modifiers forwarded to every sub-route (mirrors resources() pattern)
		var sharedArgs = {
			condition  : variables.thisRoute.condition,
			domain     : variables.thisRoute.domain,
			ssl        : variables.thisRoute.ssl,
			headers    : variables.thisRoute.headers,
			module     : variables.thisRoute.module,
			namespace  : variables.thisRoute.namespace,
			meta       : variables.thisRoute.meta,
			ai         : true,
			aiRunnable : arguments.runnable,
			statusCode : 200
		}

		// Capture runnable in local variable so closures can close over it
		var capturedRunnable = arguments.runnable

		// =====================================================================================
		// INVOKE ROUTE
		// =====================================================================================

		// POST {base}/invoke  — synchronous execution via run()
		var routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/invoke",
				"name"     : "#baseName#.invoke",
				"verbs"    : "POST",
				"response" : ( event, rc, prc ) => {
					var runnableInstance = isSimpleValue( capturedRunnable ) ? getInstance( capturedRunnable ) : capturedRunnable
					var body             = resolveAiBody( event )
					if ( isNull( body ) ) {
						return rejectAiBody( event )
					}
					var aiContext = resolveAiContext( body )
					var options   = body.options ?: {}
					options.append( aiContext, true )
					var result = runnableInstance.run( body.input ?: {}, body.params ?: {}, options )
					event.setHTTPHeader( name = "X-Thread-Id", value = aiContext.threadId )
					return {
						"output"   : result,
						"success"  : true,
						"threadId" : aiContext.threadId
					}
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// =====================================================================================
		// STREAM ROUTE
		// =====================================================================================

		// POST {base}/stream  — streaming via BoxLang SSE() BIF
		routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/stream",
				"name"     : "#baseName#.stream",
				"verbs"    : "POST",
				"response" : ( event, rc, prc ) => {
					var runnableInstance = isSimpleValue( capturedRunnable ) ? getInstance( capturedRunnable ) : capturedRunnable;
					var body             = resolveAiBody( event );
					if ( isNull( body ) ) {
						return rejectAiBody( event );
					}
					var aiContext = resolveAiContext( body );
					var options   = body.options ?: {};
					options.append( aiContext, true );

					// Headers must go out before the stream opens
					event.setHTTPHeader( name = "X-Thread-Id", value = aiContext.threadId );

					SSE(
						callback: ( emitter ) => {
							// Lead with the resolved thread id - EventSource clients cannot read
							// response headers, so this is the only way a browser caller learns a
							// server-generated threadId in time to persist it for the next request.
							emitter.send( { "threadId" : aiContext.threadId }, "thread" );

							runnableInstance.stream(
								( chunk ) => {
									if ( !emitter.isClosed() ) {
										emitter.send( chunk, "chunk" );
									}
								},
								body.input ?: {},
								body.params ?: {},
								options
							);
							if ( !emitter.isClosed() ) {
								emitter.send( "[DONE]", "done" );
								emitter.close();
							}
						},
						keepAliveInterval: getSSEDefaults().keepAliveInterval,
						cors             : getSSEDefaults().cors
					);
					return "";
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// =====================================================================================
		// BATCH ROUTE
		// =====================================================================================
		// POST {base}/batch  — run() for each item in inputs[]
		routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/batch",
				"name"     : "#baseName#.batch",
				"verbs"    : "POST",
				"response" : ( event, rc, prc ) => {
					var runnableInstance = isSimpleValue( capturedRunnable ) ? getInstance( capturedRunnable ) : capturedRunnable
					var body             = resolveAiBody( event )
					if ( isNull( body ) ) {
						return rejectAiBody( event )
					}
					var params    = body.params ?: {}
					var aiContext = resolveAiContext( body )
					var options   = body.options ?: {}
					options.append( aiContext, true )
					var inputs = body.inputs ?: []

					// Map the incoming outputs - context is resolved once per request and shared
					// by every item in the batch, same as params/options already are.
					var outputs = inputs.map( ( input ) => {
						try {
							return {
								output  : runnableInstance.run( input, params, options ),
								success : true
							};
						} catch ( any e ) {
							return { error : e.message, success : false };
						}
					} )
					event.setHTTPHeader( name = "X-Thread-Id", value = aiContext.threadId )
					return { "outputs" : outputs, "threadId" : aiContext.threadId }
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// =====================================================================================
		// INFO ROUTE
		// =====================================================================================
		// GET {base}/info  — brief endpoint metadata
		routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/info",
				"name"     : "#baseName#.info",
				"verbs"    : "GET",
				"response" : ( event, rc, prc ) => {
					var runnableInstance = isSimpleValue( capturedRunnable ) ? getInstance( capturedRunnable ) : capturedRunnable
					return {
						"name"        : runnableInstance.getName(),
						"description" : runnableInstance?.getDescription() ?: "",
						"pattern"     : basePath,
						"endpoints"   : [
							{
								"verb"        : "POST",
								"path"        : basePath & "/invoke",
								"description" : "Synchronous execution"
							},
							{
								"verb"        : "POST",
								"path"        : basePath & "/stream",
								"description" : "Streaming SSE execution"
							},
							{
								"verb"        : "POST",
								"path"        : basePath & "/batch",
								"description" : "Batch execution"
							},
							{
								"verb"        : "GET",
								"path"        : basePath & "/info",
								"description" : "Endpoint metadata"
							}
						]
					}
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs );
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// Reset fluent state for the next route definition
		variables.thisRoute = initRouteDefinition()

		return this;
	}

	/**
	 * Read the JSON request body for a toAi() sub-route - shared by invoke/stream/batch.
	 *
	 * `getHTTPContent( json: true )` yields an empty string when there is no body or the JSON is
	 * invalid, and an array or string when the JSON is not an object. None of those can carry
	 * `input`, `params` or `options`, so they are all reported as "no usable body".
	 *
	 * @event The request context
	 *
	 * @return The parsed body struct, or null when the body is missing, invalid or not a JSON object
	 */
	private any function resolveAiBody( required event ){
		var body = arguments.event.getHTTPContent( json: true )
		return isStruct( body ) ? body : javacast( "null", "" )
	}

	/**
	 * Render the 400 answer for a toAi() request whose body is not a JSON object.
	 *
	 * @event The request context
	 */
	private string function rejectAiBody( required event ){
		var payload = {
			"error"   : true,
			"message" : "The request body must be a JSON object"
		}
		arguments.event.renderData(
			type       = "json",
			data       = payload,
			statusCode = 400
		)
		return ""
	}

	/**
	 * Resolve the conversational identity/thread context for an AI request - shared by the
	 * invoke/stream/batch sub-routes toAi() registers.
	 *
	 * - `userId`: the request body's `userId` if provided, else the framework's own request/session
	 *   tracking identifier (`Controller.getUserSessionIdentifier()`) - so every call is attributable
	 *   to *someone* even when the caller doesn't manage its own user identity.
	 * - `conversationId`: passed through as-is when provided. No default is generated - an absent
	 *   conversationId means the caller isn't tracking conversations, and inventing one would imply
	 *   a continuity that doesn't exist.
	 * - `threadId`: the request body's `threadId` if provided, else a freshly generated one. Always
	 *   present in the result so the caller can echo it back on the next request to continue the
	 *   same thread, whether they supplied it or a new one had to be minted.
	 *
	 * @body The parsed JSON request body - invoke/stream/batch all pass their raw body here
	 *
	 * @return `{ userId, threadId, conversationId? }`
	 */
	private struct function resolveAiContext( required struct body ){
		var ctx = {
			"userId"   : len( arguments.body.userId ?: "" ) ? arguments.body.userId : variables.controller.getUserSessionIdentifier(),
			"threadId" : len( arguments.body.threadId ?: "" ) ? arguments.body.threadId : createUUID()
		};
		if ( len( arguments.body.conversationId ?: "" ) ) {
			ctx.conversationId = arguments.body.conversationId;
		}
		return ctx;
	}

	/**
	 * Terminates the route to expose a BoxLang MCP (Model Context Protocol) server via HTTP.
	 * This delegates the entire request to the MCP server's HTTP handler, enabling MCP clients
	 * to communicate with the server through standard HTTP.
	 *
	 * The MCP server must be registered in the BoxLang AI module (bxai) and accessible via
	 * the provided server name. The serverName may contain {placeholder} syntax to resolve
	 * a dynamic value from the RC at request time.
	 *
	 * <pre>
	 * // Expose filesystem MCP server
	 * route( "/mcp/filesystem" ).toMCP( "FileSystemServer" );
	 *
	 * // Expose database MCP server with auth
	 * route( "/mcp/database" )
	 *     .withCondition( ( route, params, event ) => event.isAuthenticated() )
	 *     .toMCP( "DatabaseServer" );
	 *
	 * // Dynamic MCP routing via URL placeholder, using the :mcpServer placeholder from the RC
	 * route( "/mcp/:mcpServer" ).toMCP();
	 * </pre>
	 *
	 * @serverName The optional name of the MCP server to expose. Defaults to empty string to allow dynamic route placeholder :mcpServer
	 *
	 * @return Router instance for chaining
	 *
	 * @throws BoxLangRequiredException If BoxLang is not the active runtime
	 * @throws ModuleNotFoundException  If the bxai module is not installed
	 * @throws InvalidArgumentException If serverName is not a non-empty string and no :mcpServer placeholder exists
	 */
	function toMCP( string serverName = "" ){
		// Guard: BoxLang + bxai must be present at route-registration time
		ensureBoxLang()

		// Validate argument
		if ( !len( trim( arguments.serverName ) ) && !findNoCase( ":mcpServer", variables.thisRoute.pattern ) ) {
			throw(
				type   : "InvalidArgumentException",
				message: "The 'serverName' argument must be a non-empty string or the route pattern must contain the ':mcpServer' placeholder"
			)
		}

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( arguments )
		}

		// Inline response closure: resolves the server name and delegates to MCPRequestProcessor
		var mcpResponseClosure = ( event, rc, prc ) => {
			var resolvedServerName                              = rc.keyExists( "mcpServer" ) ? rc.mcpServer : serverName
			return bxModules.bxai.models.mcp.MCPRequestProcessor::processHttp( resolvedServerName );
		};

		// Construct route with MCP metadata
		variables.thisRoute.append(
			{
				response   : mcpResponseClosure,
				mcp        : true,
				mcpServer  : arguments.serverName,
				statusCode : 200
			},
			true
		);

		// Register the route
		addRoute( argumentCollection = variables.thisRoute );

		// Reset fluent state for the next route definition
		variables.thisRoute = initRouteDefinition();

		return this;
	}

	/**
	 * Terminates the route by registering the family of sub-routes that expose a BoxLang AI
	 * Gateway over HTTP: inbound platform events, the URL-verification handshake platforms
	 * perform before they will POST anywhere, and the human-in-the-loop interaction endpoints.
	 *
	 * Given a base pattern (e.g. "/gateways"), the following sub-routes are registered:
	 *
	 *   POST {pattern}[/:gateway]/events                 → verify, parse, and dispatch  [202 JSON]
	 *   GET  {pattern}[/:gateway]/events                 → the platform's URL handshake [gateway's own]
	 *   GET  {pattern}/interactions/:requestID           → poll a pending interaction   [JSON]
	 *   POST {pattern}/interactions/:requestID/decisions → submit a human's decision    [JSON]
	 *   GET  {pattern}/info                              → registered gateways          [JSON]
	 *
	 * GET and POST deliberately share the `/events` path — one route answering both verbs — since
	 * a platform is given ONE URL to store and verifies it with a GET before it ever POSTs to it.
	 *
	 * Pass a `gateway` name to pin the mount to one gateway. Leave it out and the terminator
	 * inserts its own `:gateway` placeholder, so a single mount serves every gateway registered
	 * in `aiGatewayRegistry()`.
	 *
	 * Pass a `session` — a WireBox ID or a live GatewaySession from `aiGatewaySession()` — and
	 * every inbound message is dispatched as an agent turn and acked `202` immediately, without
	 * waiting on the turn: a platform webhook times out in seconds while an agent turn does not.
	 * The response reports which thread each message landed on so the caller can correlate the
	 * reply that arrives later. Leave it out and inbound events are verified and parsed only,
	 * returning the normalized messages for the application to dispatch itself.
	 *
	 * Any route modifiers already set (withCondition, withDomain, withSSL, etc.) are inherited
	 * by all five sub-routes.
	 *
	 * <pre>
	 * // One mount serving every registered gateway, dispatching into a session by WireBox ID
	 * route( "/gateways" ).toAiGateway( session: "SupportAgentSession" );
	 *
	 * // Pinned to a single gateway: POST/GET /webhooks/slack/events
	 * route( "/webhooks/slack" ).toAiGateway( "slack", "SupportAgentSession" );
	 *
	 * // Verify and parse only, dispatching nothing
	 * route( "/gateways" ).toAiGateway();
	 * </pre>
	 *
	 * @gateway The registered gateway name to pin this mount to, or empty for a `:gateway` placeholder mount
	 * @session A WireBox ID or a live GatewaySession to dispatch into, or empty to parse without dispatching
	 *
	 * @return Router instance for chaining
	 *
	 * @throws BoxLangRequiredException If BoxLang is not the active runtime
	 * @throws ModuleNotFoundException  If the bxai module is not installed
	 * @throws InvalidArgumentException If session is not a WireBox ID string or an object
	 */
	function toAiGateway( string gateway = "", any session = "" ){
		// Guard: BoxLang + bxai must be present at route-registration time
		ensureBoxLang()

		// Validate argument type
		if (
			( !isSimpleValue( arguments.session ) && !isObject( arguments.session ) ) ||
			isNumeric( arguments.session )
		) {
			throw(
				type   : "InvalidArgumentException",
				message: "The 'session' argument must be a WireBox ID string or a GatewaySession instance"
			)
		}

		// Capture base path and route name from the current fluent state, exactly as toAi() does,
		// then build each sub-route as its own explicit routeArgs struct.
		var basePath = variables.thisRoute.pattern
		var baseName = len( variables.thisRoute.name ) ? variables.thisRoute.name : basePath

		// A pinned mount needs no placeholder; an unpinned one takes the gateway name from the URL.
		var gatewaySegment = len( trim( arguments.gateway ) ) ? "" : "/:gateway"

		// Shared modifiers forwarded to every sub-route (mirrors toAi()/resources()).
		// `gateway` here is the route-metadata FLAG — the name it was pinned to is `gatewayName`.
		var sharedArgs = {
			condition      : variables.thisRoute.condition,
			domain         : variables.thisRoute.domain,
			ssl            : variables.thisRoute.ssl,
			headers        : variables.thisRoute.headers,
			module         : variables.thisRoute.module,
			namespace      : variables.thisRoute.namespace,
			meta           : variables.thisRoute.meta,
			gateway        : true,
			gatewayName    : arguments.gateway,
			gatewaySession : arguments.session,
			statusCode     : 200
		}

		// Captured in local variables so the closures can close over them
		var pinnedGateway   = arguments.gateway
		var capturedSession = arguments.session

		// =====================================================================================
		// EVENTS ROUTE
		// =====================================================================================

		// GET/POST {base}[/:gateway]/events — one route, because a platform is given ONE URL and
		// verifies it with a GET before it ever POSTs to it. Two routes sharing a pattern would
		// merge into one anyway (see addRoute), so the verb branch lives inside the closure.
		var routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath##gatewaySegment#/events",
				"name"     : "#baseName#.gateway.events",
				"verbs"    : "GET,POST",
				"response" : ( event, rc, prc ) => {
					var gatewayName = resolveGatewayName( pinnedGateway, rc )

					// The platform's URL-verification handshake, answered by the gateway itself
					if ( event.getHTTPMethod() == "GET" ) {
						return writeGatewayResult(
							event,
							bxModules.bxai.models.gateway.http.GatewayRequestProcessor::processHandshake(
								gatewayName,
								rc
							)
						);
					}

					var gatewaySession = resolveGatewaySession( capturedSession )
					var result         = "";

					// Passed positionally rather than as a null-valued named argument, so a mount
					// with no session is genuinely a parse-only call.
					if ( isNull( gatewaySession ) ) {
						result = bxModules.bxai.models.gateway.http.GatewayRequestProcessor::processInbound(
							gatewayName,
							event.getHTTPContent(),
							getGatewayRequestHeaders()
						);
					} else {
						result = bxModules.bxai.models.gateway.http.GatewayRequestProcessor::processInbound(
							gatewayName,
							event.getHTTPContent(),
							getGatewayRequestHeaders(),
							gatewaySession
						);
					}

					return writeGatewayResult( event, result );
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// =====================================================================================
		// INTERACTION ROUTE
		// =====================================================================================

		// GET {base}/interactions/:requestID — poll a pending human-in-the-loop interaction
		routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/interactions/:requestID",
				"name"     : "#baseName#.gateway.interaction",
				"verbs"    : "GET",
				"response" : ( event, rc, prc ) => {
					var result = bxModules.bxai.models.gateway.http.GatewayRequestProcessor::readInteraction(
						rc.requestID ?: ""
					);
					return writeGatewayResult( event, result );
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// =====================================================================================
		// DECISION ROUTE
		// =====================================================================================

		// POST {base}/interactions/:requestID/decisions — submit a human's signed decision
		routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/interactions/:requestID/decisions",
				"name"     : "#baseName#.gateway.decision",
				"verbs"    : "POST",
				"response" : ( event, rc, prc ) => {
					var result = bxModules.bxai.models.gateway.http.GatewayRequestProcessor::submitDecision(
						rc.requestID ?: "",
						event.getHTTPContent(),
						getGatewayRequestHeaders()
					);
					return writeGatewayResult( event, result );
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// =====================================================================================
		// INFO ROUTE
		// =====================================================================================

		// GET {base}/info — what this mount serves, and which gateways are registered behind it
		routeArgs = sharedArgs
			.copy()
			.append( {
				"pattern"  : "#basePath#/info",
				"name"     : "#baseName#.gateway.info",
				"verbs"    : "GET",
				"response" : ( event, rc, prc ) => {
					var registered = aiGatewayRegistry().listGateways()
					if ( len( pinnedGateway ) ) {
						registered = registered.filter( ( key, gateway ) => key == pinnedGateway )
					}

					return {
						"pattern"    : basePath,
						"gateway"    : pinnedGateway,
						"dispatches" : !isNull( resolveGatewaySession( capturedSession ) ),
						"gateways"   : registered,
						"endpoints"  : [
							{
								"verb"        : "POST",
								"path"        : basePath & gatewaySegment & "/events",
								"description" : "Inbound platform event"
							},
							{
								"verb"        : "GET",
								"path"        : basePath & gatewaySegment & "/events",
								"description" : "Platform URL verification handshake"
							},
							{
								"verb"        : "GET",
								"path"        : basePath & "/interactions/:requestID",
								"description" : "Poll a pending human interaction"
							},
							{
								"verb"        : "POST",
								"path"        : basePath & "/interactions/:requestID/decisions",
								"description" : "Submit a human decision"
							},
							{
								"verb"        : "GET",
								"path"        : basePath & "/info",
								"description" : "Endpoint metadata"
							}
						]
					}
				}
			} )

		// process a with closure if not empty
		if ( !variables.withClosure.isEmpty() ) {
			processWith( routeArgs )
		}
		// Register the route
		addRoute( argumentCollection = routeArgs )

		// Reset fluent state for the next route definition
		variables.thisRoute = initRouteDefinition()

		return this;
	}

	/**
	 * Which gateway a toAiGateway() sub-route is talking to: the name the mount was pinned to
	 * always wins, so a `:gateway` placeholder (or a stray `gateway` value in the request
	 * collection) can never redirect a pinned mount at another gateway.
	 *
	 * @pinnedGateway The name passed to toAiGateway(), empty for a placeholder mount
	 * @rc            The request collection, carrying the matched `:gateway` placeholder
	 */
	private string function resolveGatewayName( required string pinnedGateway, required struct rc ){
		return len( arguments.pinnedGateway ) ? arguments.pinnedGateway : ( arguments.rc.gateway ?: "" );
	}

	/**
	 * Resolve the GatewaySession a toAiGateway() route dispatches into: a live instance is used
	 * as-is, a WireBox ID is resolved per request (so registering the route never forces the
	 * session to be constructed), and an empty value means "parse, don't dispatch".
	 *
	 * @session The `session` argument toAiGateway() was given
	 *
	 * @return The GatewaySession, or null when the route dispatches nothing
	 */
	private any function resolveGatewaySession( required any session ){
		if ( isObject( arguments.session ) ) {
			return arguments.session;
		}
		if ( !len( trim( arguments.session ) ) ) {
			return javacast( "null", "" );
		}
		return getInstance( arguments.session );
	}

	/**
	 * The inbound request headers, for gateway signature verification. Defensive in exactly the
	 * way RequestContext.getHTTPHeader() is: read from a thread there is no request to read.
	 */
	private struct function getGatewayRequestHeaders(){
		try {
			return getHTTPRequestData( false ).headers;
		} catch ( any e ) {
			return {};
		}
	}

	/**
	 * Render a bx-ai gateway result as the response.
	 *
	 * Both the status code and the content type come back from the gateway per request — a 401
	 * on a bad signature, a plain-text challenge echo on a handshake — so this renders directly
	 * instead of returning a body for the route's static `statusCode` to wrap.
	 *
	 * @event  The request context
	 * @result The `{ statusCode, body, contentType, headers }` result from GatewayRequestProcessor
	 */
	private any function writeGatewayResult( required event, required struct result ){
		var contentType   = arguments.result.contentType ?: "application/json";
		var thisEvent     = arguments.event;
		var resultHeaders = arguments.result.headers ?: {};

		resultHeaders.each( ( key, value ) => {
			thisEvent.setHTTPHeader( name = key, value = value );
		} );

		thisEvent.renderData(
			type        = findNoCase( "json", contentType ) ? "JSON" : "PLAIN",
			data        = arguments.result.body ?: {},
			contentType = contentType,
			statusCode  = arguments.result.statusCode ?: 200
		);

		return "";
	}

	/**
	 * Composes the base URL for the server using the following composition:
	 * - protocol
	 * - host + port
	 * - routing app mapping
	 * - full Url routing or front controller routing
	 */
	string function composeRoutingUrl(){
		var headers = getHTTPRequestData( false ).headers;
		return (
			// Protocol
			variables.controller
				.getRequestService()
				.getContext()
				.isSSL() ? "https://" : "http://"
		) &
		(
			headers.keyExists( "x-forwarded-host" ) && len( headers[ "x-forwarded-host" ] ) ? headers[
				"x-forwarded-host"
			] : CGI.HTTP_HOST
		) & // multi-host
		composeRoutingPath(); // Routing Path
	}

	/**
	 * Composes the base routing path with no host or protocol
	 */
	string function composeRoutingPath(){
		return variables.controller.getSetting( "RoutingAppMapping" );
	}

	/*****************************************************************************************/
	/************************************ PRIVATE ********************************************/
	/*****************************************************************************************/

	/**
	 * Get the correct route actions based on only and except lists
	 *
	 * @initial The initial set of route actions
	 * @only    Limit actions with only
	 * @except  Exclude actions with except
	 */
	private struct function filterRouteActions(
		required struct initial,
		array only   = [],
		array except = []
	){
		var actionSet = arguments.initial;

		if ( structKeyExists( arguments, "only" ) && !isNull( arguments.only ) && !arrayIsEmpty( arguments.only ) ) {
			actionSet = {};
			for ( var HTTPVerb in arguments.initial ) {
				var methodName = arguments.initial[ HTTPVerb ];
				for ( var onlyAction in arguments.only ) {
					if ( compareNoCase( methodName, onlyAction ) == 0 ) {
						structInsert( actionSet, HTTPVerb, onlyAction );
					}
				}
			}
		}

		if (
			structKeyExists( arguments, "except" ) && !isNull( arguments.except ) && !arrayIsEmpty(
				arguments.except
			)
		) {
			for ( var HTTPVerb in arguments.initial ) {
				var methodName = arguments.initial[ HTTPVerb ];
				for ( var exceptAction in arguments.except ) {
					if ( compareNoCase( methodName, exceptAction ) == 0 ) {
						structDelete( actionSet, HTTPVerb );
					}
				}
			}
		}

		return actionSet;
	}

	/**
	 * Process route optionals
	 *
	 * @thisRoute The route structure
	 */
	private function processRouteOptionals( required struct thisRoute ){
		var base      = "";
		var optionals = "";

		// Parse our base & optionals strings
		arguments.thisRoute.pattern
			.listToArray( "/" )
			.each( function( item ){
				// Check for ?
				if ( not findNoCase( "?", item ) ) {
					base = base & item & "/";
				} else {
					optionals = optionals & replaceNoCase( item, "?", "", "all" ) & "/";
				}
			} );

		// Register our optionals
		var routeList = base & optionals;
		optionals
			.listToArray( "/" )
			.each( function( item ){
				// Create new route
				thisRoute.pattern = routeList;
				// Register route
				addRoute( argumentCollection = thisRoute );
				// Remove last bit
				routeList = listDeleteAt( routeList, listLen( routeList, "/" ), "/" );
			} );

		// Setup the base route again
		arguments.thisRoute.pattern = base;
		// Register the final route
		addRoute( argumentCollection = arguments.thisRoute );
	}

}
