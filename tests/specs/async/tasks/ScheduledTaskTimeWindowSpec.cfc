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
					var t = scheduler.task( "test" );
					t.startOnTime( "10:00" );
					expect( function(){
						t.endOnTime( "09:00" );
					} ).toThrow( "InvalidTimeWindowException" );
				} );

				it( "rejects a start time after an existing end time", function(){
					var t = scheduler.task( "test" );
					t.endOnTime( "09:00" );
					expect( function(){
						t.startOnTime( "10:00" );
					} ).toThrow( "InvalidTimeWindowException" );
				} );

				it( "accepts a normal window", function(){
					var t = scheduler.task( "test" ).between( "08:00", "17:00" );
					expect( t.getStartTime() ).toBe( "08:00" );
					expect( t.getEndTime() ).toBe( "17:00" );
				} );

				it( "accepts a window that starts and ends at the same time", function(){
					var t = scheduler.task( "test" ).between( "08:00", "08:00" );
					expect( t.getEndTime() ).toBe( "08:00" );
				} );

				it( "accepts a start time alone", function(){
					var t = scheduler.task( "test" ).startOnTime( "23:00" );
					expect( t.getStartTime() ).toBe( "23:00" );
				} );

				it( "accepts an end time alone", function(){
					var t = scheduler.task( "test" ).endOnTime( "01:00" );
					expect( t.getEndTime() ).toBe( "01:00" );
				} );

				it( "can replace an existing window with between()", function(){
					var t = scheduler.task( "test" ).between( "08:00", "09:00" );
					t.between( "13:00", "14:00" );
					expect( t.getStartTime() ).toBe( "13:00" );
					expect( t.getEndTime() ).toBe( "14:00" );
				} );

				it( "keeps the previous window when a new one is rejected", function(){
					var t = scheduler.task( "test" ).between( "08:00", "09:00" );
					expect( function(){
						t.between( "22:00", "06:00" );
					} ).toThrow( "InvalidTimeWindowException" );
					expect( t.getStartTime() ).toBe( "08:00" );
					expect( t.getEndTime() ).toBe( "09:00" );
				} );

				it( "is not constrained when now is inside the window", function(){
					var t = scheduler.task( "test" ).between( "00:00", "23:59" );
					expect( t.isConstrained() ).toBeFalse();
				} );
			} );
		} );
	}

}
