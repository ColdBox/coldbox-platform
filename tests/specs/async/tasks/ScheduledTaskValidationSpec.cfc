/**
 * Scheduled task validation specs (COLDBOX-1488)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduled task validation", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" ).setTimezone( "America/Chicago" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown();
			} );

			describe( "validates the frequency it is given (COLDBOX-1488)", function(){
				it( "rejects an every() period of zero or less", function(){
					expect( function(){
						scheduler.task( "test" ).every( 0 );
					} ).toThrow( "InvalidPeriodException" );
					expect( function(){
						scheduler.task( "test" ).every( -5, "seconds" );
					} ).toThrow( "InvalidPeriodException" );
				} );

				it( "rejects an unknown every() time unit when it is set", function(){
					expect( function(){
						scheduler.task( "test" ).every( 1, "fortnights" );
					} ).toThrow( "InvalidTimeUnitException" );
				} );

				it( "rejects a negative spacedDelay() and an unknown unit", function(){
					expect( function(){
						scheduler.task( "test" ).spacedDelay( -1, "seconds" );
					} ).toThrow( "InvalidPeriodException" );
					expect( function(){
						scheduler.task( "test" ).spacedDelay( 1, "bogus" );
					} ).toThrow( "InvalidTimeUnitException" );
				} );

				it( "rejects a negative delay() and an unknown unit", function(){
					expect( function(){
						scheduler.task( "test" ).delay( -1, "seconds" );
					} ).toThrow( "InvalidDelayException" );
					expect( function(){
						scheduler.task( "test" ).delay( 1, "bogus" );
					} ).toThrow( "InvalidTimeUnitException" );
				} );

				it( "keeps accepting valid values, a zero delay and the singular unit names", function(){
					var t = scheduler.task( "test" ).delay( 0, "seconds" ).every( 1, "minute" );
					expect( t.getPeriod() ).toBe( 1 );
					expect( t.getDelay() ).toBe( 0 );
					expect( scheduler.task( "b" ).spacedDelay( 0, "seconds" ).getSpacedDelay() ).toBe( 0 );
				} );

				it( "does not change a task when a value is rejected", function(){
					var t = scheduler.task( "test" ).every( 5, "minutes" );
					try {
						t.every( 0, "seconds" );
					} catch ( InvalidPeriodException e ) {
					}
					expect( t.getPeriod() ).toBe( 5 );
					expect( t.getTimeUnit() ).toBe( "minutes" );
				} );
			} );
		} );
	}

}
