/**
 * Scheduled task delay unit specs (COLDBOX-1485)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduled task delay unit", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" ).setTimezone( "America/Chicago" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown();
			} );

			describe( "can have a delay in a different time unit than its period (COLDBOX-1485)", function(){
				it( "keeps a delay in a coarser unit than the period", function(){
					var t = scheduler.task( "test" );
					t.delay( 10, "minutes" ).every( 30, "seconds" );
					t.start();
					expect( t.getDelay() ).toBe( 600 );
					expect( t.getPeriod() ).toBe( 30 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "keeps a delay in a finer unit than the period", function(){
					var t = scheduler.task( "test" );
					t.delay( 10, "minutes" ).every( 1, "hours" );
					t.start();
					expect( t.getDelay() ).toBe( 10 );
					expect( t.getPeriod() ).toBe( 60 );
					expect( t.getTimeUnit() ).toBe( "minutes" );
				} );

				it( "does not round a short delay away when the period is long", function(){
					var t = scheduler.task( "test" );
					t.delay( 500, "milliseconds" ).every( 1, "hours" );
					t.start();
					expect( t.getDelay() ).toBe( 500 );
					expect( t.getPeriod() ).toBe( 3600000 );
					expect( t.getTimeUnit() ).toBe( "milliseconds" );
				} );

				it( "converts the spaced delay with the period", function(){
					var t = scheduler.task( "test" );
					t.delay( 10, "seconds" ).every( 1, "minutes" );
					t.withNoOverlaps();
					t.start();
					expect( t.getDelay() ).toBe( 10 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getPeriod() ).toBe( 60 );
					expect( t.getSpacedDelay() ).toBe( 60 );
				} );

				it( "keeps the delay of a one time task whose unit is not the default", function(){
					var t = scheduler.task( "test" ).delay( 5, "seconds" );
					t.start();
					expect( t.getDelay() ).toBe( 5000 );
					expect( t.getTimeUnit() ).toBe( "milliseconds" );
				} );

				it( "leaves the delay alone when the units already match", function(){
					var t = scheduler.task( "test" );
					t.delay( 5, "minutes" ).every( 1, "minutes" );
					t.start();
					expect( t.getDelay() ).toBe( 5 );
					expect( t.getPeriod() ).toBe( 1 );
					expect( t.getTimeUnit() ).toBe( "minutes" );
				} );
			} );
		} );
	}

}
