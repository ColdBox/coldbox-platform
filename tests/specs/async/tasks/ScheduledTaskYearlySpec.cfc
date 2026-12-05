/**
 * Scheduled task yearly specs (COLDBOX-1487)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduled task yearly", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" ).setTimezone( "America/Chicago" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown();
			} );

			describe( "can run once a year on a date (COLDBOX-1487)", function(){
				it( "rejects an invalid month", function(){
					expect( function(){
						scheduler.task( "test" ).everyYearOn( 13, 1 );
					} ).toThrow( "InvalidDateException" );
					expect( function(){
						scheduler.task( "test" ).everyYearOn( 0, 1 );
					} ).toThrow( "InvalidDateException" );
				} );

				it( "rejects a day that is not in the month", function(){
					expect( function(){
						scheduler.task( "test" ).everyYearOn( 2, 30 );
					} ).toThrow( "InvalidDateException" );
					expect( function(){
						scheduler.task( "test" ).everyYearOn( 4, 31 );
					} ).toThrow( "InvalidDateException" );
					expect( function(){
						scheduler.task( "test" ).everyYearOn( 1, 0 );
					} ).toThrow( "InvalidDateException" );
				} );

				it( "rejects a badly formatted time", function(){
					expect( function(){
						scheduler.task( "test" ).everyYearOn( 1, 1, "25:00" );
					} ).toThrow( "InvalidTimeException" );
				} );

				it( "ticks every day instead of every 365 days", function(){
					var t = scheduler.task( "test" ).everyYearOn( 6, 15, "08:30" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getAnnually() ).toBeTrue();
				} );

				it( "starts on the next time of the date", function(){
					var t    = scheduler.task( "test" ).everyYearOn( 6, 15, "08:30" );
					var next = createObject( "java", "java.time.LocalDateTime" ).parse( t.getStats().nextRun );
					expect( next.getMonthValue() ).toBe( 6 );
					expect( next.getDayOfMonth() ).toBe( 15 );
					expect( next.getHour() ).toBe( 8 );
					expect( next.getMinute() ).toBe( 30 );
					expect( next.isBefore( t.getJavaNow() ) ).toBeFalse();
				} );

				it( "accepts Feb 29 and starts on a leap day", function(){
					var t    = scheduler.task( "test" ).everyYearOn( 2, 29 );
					var next = createObject( "java", "java.time.LocalDateTime" ).parse( t.getStats().nextRun );
					expect( next.getMonthValue() ).toBe( 2 );
					expect( next.getDayOfMonth() ).toBe( 29 );
					expect( createObject( "java", "java.time.Year" ).isLeap( javacast( "long", next.getYear() ) ) ).toBeTrue();
				} );

				it( "is constrained on every other day than its date", function(){
					var today    = scheduler.task( "a" ).getJavaNow();
					var tomorrow = today.plusDays( javacast( "long", 1 ) );
					var onToday  = scheduler.task( "b" ).everyYearOn( today.getMonthValue(), today.getDayOfMonth() );
					var onTmrw   = scheduler.task( "c" ).everyYearOn( tomorrow.getMonthValue(), tomorrow.getDayOfMonth() );
					expect( onToday.isConstrained() ).toBeFalse();
					expect( onTmrw.isConstrained() ).toBeTrue();
				} );

				it( "reports the next date after a run, not the next tick", function(){
					var today = scheduler.task( "a" ).getJavaNow();
					var t     = scheduler
						.task( "test" )
						.call( function(){
							return 1;
						} )
						.everyYearOn( today.getMonthValue(), today.getDayOfMonth() );
					t.run();
					var next = createObject( "java", "java.time.LocalDateTime" ).parse( t.getStats().nextRun );
					expect( next.getMonthValue() ).toBe( today.getMonthValue() );
					expect( next.getDayOfMonth() ).toBe( today.getDayOfMonth() );
					expect( next.getYear() ).toBe( today.getYear() + 1 );
				} );
			} );
		} );
	}

}
