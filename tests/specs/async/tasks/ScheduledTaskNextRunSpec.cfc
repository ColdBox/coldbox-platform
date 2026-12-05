/**
 * Scheduled task next run specs (COLDBOX-1486)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduled task next run", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" ).setTimezone( "America/Chicago" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown();
			} );

			describe( "reports the next run of a task with a delay (COLDBOX-1486)", function(){
				// Whole minutes from now to the task's next run
				function minutesToNextRun( required t ){
					var next = createObject( "java", "java.time.LocalDateTime" ).parse( t.getStats().nextRun );
					return createObject( "java", "java.time.temporal.ChronoUnit" ).MINUTES.between(
						t.getJavaNow(),
						next
					);
				}

				it( "is the delay when delay() comes before every()", function(){
					var t = scheduler.task( "test" ).delay( 10, "minutes" ).every( 1, "hours" );
					expect( minutesToNextRun( t ) ).toBeBetween( 9, 10 );
				} );

				it( "is the delay when every() comes before delay()", function(){
					var t = scheduler.task( "test" ).every( 1, "hours" ).delay( 10, "minutes" );
					expect( minutesToNextRun( t ) ).toBeBetween( 9, 10 );
				} );

				it( "is the delay when only delay() is set", function(){
					var t = scheduler.task( "test" ).delay( 10, "minutes" );
					expect( minutesToNextRun( t ) ).toBeBetween( 9, 10 );
				} );

				it( "is now when there is no delay", function(){
					var t = scheduler.task( "test" ).every( 1, "hours" );
					expect( minutesToNextRun( t ) ).toBe( 0 );
				} );

				it( "is one period after a run", function(){
					var t = scheduler.task( "test" ).delay( 10, "minutes" ).every( 1, "hours" );
					t.call( function(){
						return 1;
					} );
					t.run();
					expect( minutesToNextRun( t ) ).toBeBetween( 59, 60 );
				} );

				it( "is one period after a tick that the constraints skipped", function(){
					var t = scheduler
						.task( "test" )
						.call( function(){
							return 1;
						} )
						.delay( 10, "minutes" )
						.every( 1, "hours" )
						.when( function(){
							return false;
						} );
					t.run();
					expect( minutesToNextRun( t ) ).toBeBetween( 59, 60 );
				} );
			} );
		} );
	}

}
