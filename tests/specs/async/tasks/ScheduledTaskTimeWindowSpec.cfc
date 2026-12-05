/**
 * Scheduled task time window specs (COLDBOX-1484)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduled task time window", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" ).setTimezone( "America/Chicago" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown();
			} );

			describe( "can have a daily time window", function(){
				it( "rejects a window that ends before it starts (COLDBOX-1484)", function(){
					expect( function(){
						scheduler.task( "test" ).between( "22:00", "06:00" );
					} ).toThrow( "InvalidTimeWindowException" );
				} );

				it( "rejects an end time before an existing start time", function(){
					expect( function(){
						scheduler.task( "test" ).startOnTime( "10:00" ).endOnTime( "09:00" );
					} ).toThrow( "InvalidTimeWindowException" );
				} );

				it( "rejects a start time after an existing end time", function(){
					expect( function(){
						scheduler.task( "test" ).endOnTime( "09:00" ).startOnTime( "10:00" );
					} ).toThrow( "InvalidTimeWindowException" );
				} );

				it( "accepts a normal window, a one minute window and a single bound", function(){
					expect( scheduler.task( "a" ).between( "08:00", "17:00" ).getStartTime() ).toBe( "08:00" );
					expect( scheduler.task( "b" ).between( "08:00", "08:00" ).getEndTime() ).toBe( "08:00" );
					expect( scheduler.task( "c" ).startOnTime( "23:00" ).getStartTime() ).toBe( "23:00" );
					expect( scheduler.task( "d" ).endOnTime( "01:00" ).getEndTime() ).toBe( "01:00" );
				} );

				it( "can replace an existing window with between()", function(){
					var t = scheduler.task( "test" ).between( "08:00", "09:00" ).between( "13:00", "14:00" );
					expect( t.getStartTime() ).toBe( "13:00" );
					expect( t.getEndTime() ).toBe( "14:00" );
				} );

				it( "keeps the previous window when a new one is rejected", function(){
					var t = scheduler.task( "test" ).between( "08:00", "09:00" );
					try {
						t.between( "22:00", "06:00" );
					} catch ( InvalidTimeWindowException e ) {
					}
					expect( t.getStartTime() ).toBe( "08:00" );
					expect( t.getEndTime() ).toBe( "09:00" );
				} );

				it( "is not constrained when now is inside the window", function(){
					var t = scheduler.task( "test" ).between( "00:00", "23:59" );
					expect( t.isConstrained() ).toBeFalse();
				} );

				it( "is constrained when now is outside the window", function(){
					var nowHour = hour( now() );
					var start   = numberFormat( ( nowHour + 2 ) % 24, "00" ) & ":00";
					var end     = "23:59";
					// Only build a same-day window that starts later than now
					if ( ( nowHour + 2 ) % 24 > nowHour ) {
						var t = scheduler.task( "test" ).between( start, end );
						expect( t.isConstrained() ).toBeTrue();
					}
				} );
			} );
		} );
	}

}
