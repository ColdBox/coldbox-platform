component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		// all your suites go here.
		describe( "Scheduled Task", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" ).setTimezone( "America/Chicago" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown();
			} );

			it( "can be created", function(){
				var t = scheduler.task( "test" );
				expect( t.getName() ).toBe( "test" );
				expect( t.hasScheduler() ).toBeTrue();
			} );

			it( "can have truth based restrictions using when()", function(){
				var t = scheduler
					.task( "test" )
					.when( function(){
						return true;
					} );
				expect( isClosure( t.getWhenClosure() ) ).toBeTrue();
			} );

			it( "can set a timezone", function(){
				var t = scheduler.task( "test" ).setTimezone( "America/Chicago" );
				expect( t.getTimezone().toString() ).toBe( "America/Chicago" );
			} );

			it( "can be disabled", function(){
				var t = scheduler.task( "test" );
				expect( t.isDisabled() ).toBeFalse();
				expect( t.disable().isDisabled() ).toBeTrue();
			} );

			it( "can run and set a last result with a value", function(){
				var t = scheduler.task( "test" );
				t.call( function(){
					return "test";
				} );
				expect( t.getLastResult().isPresent() ).toBeFalse();
				t.run( force: true );
				expect( t.getLastResult().get() ).toBe( "test" );
			} );

			describe( "can have life cycle methods", function(){
				it( "can call before", function(){
					var t = scheduler
						.task( "test" )
						.before( function(){
							return true;
						} );
					expect( isClosure( t.getBeforeTask() ) ).toBeTrue();
				} );
				it( "can call after", function(){
					var t = scheduler
						.task( "test" )
						.after( function(){
							return true;
						} );
					expect( isClosure( t.getafterTask() ) ).toBeTrue();
				} );
				it( "can call onTaskSuccess", function(){
					var t = scheduler
						.task( "test" )
						.onSuccess( function(){
							return true;
						} );
					expect( isClosure( t.getonTaskSuccess() ) ).toBeTrue();
				} );
				it( "can call onTaskFailure", function(){
					var t = scheduler
						.task( "test" )
						.onFailure( function(){
							return true;
						} );
					expect( isClosure( t.getonTaskFailure() ) ).toBeTrue();
				} );
			} );

			describe( "can register multiple frequencies using everyXXX() method calls", function(){
				var timeUnits = [
					"days",
					"hours",
					"microseconds",
					"milliseconds",
					"minutes",
					"nanoseconds",
					"seconds"
				];

				timeUnits.each( function( thisUnit ){
					it(
						title = "can register every 5 #thisUnit# as a time unit",
						body  = function( data ){
							var t = scheduler.task( "test" ).every( 5, data.unit );
							expect( t.getPeriod() ).toBe( 5 );
							expect( t.getTimeUnit() ).toBe( data.unit );
						},
						data = { unit : thisUnit }
					);
				} );

				it( "can register using everyMinute()", function(){
					var t = scheduler.task( "test" ).everyMinute();
					expect( t.getPeriod() ).toBe( 1 );
					expect( t.getTimeUnit() ).toBe( "minutes" );
				} );

				it( "can register everyHour()", function(){
					var t = scheduler.task( "test" ).everyHour();
					expect( t.getPeriod() ).toBe( 1 );
					expect( t.getTimeUnit() ).toBe( "hours" );
				} );

				it( "can register everyHourAt()", function(){
					var t = scheduler.task( "test" ).everyHourAt( 15 );
					expect( t.getDelay() ).notToBeEmpty();
					expect( t.getPeriod() ).toBe( 3600 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyDay()", function(){
					var t = scheduler.task( "test" ).everyDay();
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyDayAt()", function(){
					var t = scheduler.task( "test" ).everyDayAt( "04:00" );
					expect( t.getDelay() ).notToBeEmpty();
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyWeek()", function(){
					var t = scheduler.task( "test" ).everyWeek();
					expect( t.getPeriod() ).toBe( 604800 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyWeekOn()", function(){
					var t = scheduler.task( "test" ).everyWeekOn( 4, "09:00" );
					expect( t.getPeriod() ).toBe( 604800 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyMonth()", function(){
					var t = scheduler.task( "test" ).everyMonth();
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyMonthOn()", function(){
					var t = scheduler.task( "test" ).everyMonthOn( 10, "09:00" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyYear()", function(){
					var t = scheduler.task( "test" ).everyYear();
					// It ticks daily and runs only on its date, so leap years do not move it
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can register everyYearOn()", function(){
					var t = scheduler.task( "test" ).everyYearOn( 4, 15, "09:00" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
				} );

				it( "can align every() + startOnTime() to the next period boundary instead of firing immediately", function(){
					var t = scheduler
						.task( "test" )
						.every( 1800, "seconds" )
						.startOnTime( "00:00" );
					t.start();
					expect( t.getDelay() ).toBeGT( 0 );
					expect( t.getDelay() ).toBeLTE( 1800 );
				} );

				it( "every() without startOnTime() still fires immediately (unchanged behavior)", function(){
					var t = scheduler.task( "test" ).every( 1800, "seconds" );
					t.start();
					expect( t.getDelay() ).toBe( 0 );
				} );

				it( "explicit delay() takes precedence over startOnTime() alignment", function(){
					var t = scheduler
						.task( "test" )
						.every( 1800, "seconds" )
						.startOnTime( "00:00" )
						.delay( 5, "seconds", true );
					t.start();
					expect( t.getDelay() ).toBe( 5 );
				} );

				it( "keeps spacedDelay consistent with the converted period/timeUnit when withNoOverlaps() is combined with startOnTime()/between() (COLDBOX-1434)", function(){
					var t = scheduler
						.task( "test" )
						.every( 1, "minutes" )
						.between( "00:00", "23:59" )
						.withNoOverlaps();
					t.start();

					// startOnTime()/between() align the period to seconds : 1 minute -> 60 seconds
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getPeriod() ).toBe( 60 );
					// spacedDelay must be derived from the ALREADY converted period, not the
					// original "1" ( minute ) value, or it gets scheduled as 1 second instead of 60
					expect( t.getSpacedDelay() ).toBe( t.getPeriod() );
				} );

				it( "keeps spacedDelay consistent for withNoOverlaps() without a start time (unchanged behavior)", function(){
					var t = scheduler
						.task( "test" )
						.every( 1, "minutes" )
						.withNoOverlaps();
					t.start();

					expect( t.getTimeUnit() ).toBe( "minutes" );
					expect( t.getPeriod() ).toBe( 1 );
					expect( t.getSpacedDelay() ).toBe( t.getPeriod() );
				} );

				it( "does not override an explicitly set spacedDelay() when combined with startOnTime()", function(){
					var t = scheduler
						.task( "test" )
						.every( 1, "minutes" )
						.startOnTime( "00:00" )
						.spacedDelay( 3600, "seconds" )
						.withNoOverlaps();
					t.start();

					expect( t.getSpacedDelay() ).toBe( 3600 );
				} );
			} );

			describe( "can register frequencies with constraints", function(){
				it( "can register to fire onFirstBusinessDayOfTheMonth()", function(){
					var t = scheduler.task( "test" ).onFirstBusinessDayOfTheMonth( "09:00" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getTaskTime() ).toBe( "09:00" );
					expect( t.getFirstBusinessDay() ).toBeTrue();
				} );

				it( "can register to fire onLastBusinessDayOfTheMonth()", function(){
					var t = scheduler.task( "test" ).onLastBusinessDayOfTheMonth( "09:00" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getLastBusinessDay() ).toBeTrue();
				} );


				it( "can register to fire onWeekends()", function(){
					var t = scheduler.task( "test" ).onWeekends( "09:00" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getWeekends() ).toBeTrue();
					expect( t.getWeekdays() ).toBeFalse();
				} );

				it( "can register to fire onWeekdays()", function(){
					var t = scheduler.task( "test" ).onWeekdays( "09:00" );
					expect( t.getPeriod() ).toBe( 86400 );
					expect( t.getTimeUnit() ).toBe( "seconds" );
					expect( t.getWeekends() ).toBeFalse();
					expect( t.getWeekdays() ).toBeTrue();
				} );

				var daysOfTheWeek = [
					"mondays",
					"tuesdays",
					"wednesdays",
					"thursdays",
					"fridays",
					"saturdays",
					"sundays"
				];
				daysOfTheWeek.each( function( thisDay ){
					it(
						title = "can register to fire on the #thisDay#",
						body  = function( data ){
							var t = scheduler.task( "test" );

							invoke( t, "on#data.thisDay#" );

							expect( t.getPeriod() ).toBe( 604800 );
							expect( t.getTimeUnit() ).toBe( "seconds" );
						},
						data = { thisDay : thisDay }
					);
				} );
			} );

			it( "can register tasks with no overlaps", function(){
				var t = scheduler
					.task( "test" )
					.everyMinute()
					.withNoOverlaps();
				expect( t.getPeriod() ).toBe( 1 );
				expect( t.getNoOverlaps() ).toBeTrue();
				expect( t.getTimeUnit() ).toBe( "minutes" );
			} );

			describe( "can have multiple constraints", function(){
				it( "can have a truth value constraint", function(){
					var t = scheduler
						.task( "test" )
						.when( function(){
							return false;
						} );
					expect( t.isConstrained() ).toBeTrue();
				} );

				it( "can have a day of the month constraint", function(){
					var t      = scheduler.task( "test" );
					var target = t
						.getJavaNow()
						.plusDays( javacast( "long", 3 ) )
						.getDayOfMonth();
					t.setDayOfTheMonth( target );

					var jNow = t.getJavaNow();
					expect( t.isConstrained() ).toBeTrue( "Day is : #target#" );

					var target = t.getJavaNow().getDayOfMonth();
					t.setDayOfTheMonth( t.getJavaNow().getDayOfMonth() );
					expect( t.isConstrained() ).toBeFalse( "!Day is #target#" );
				} );

				it( "clamps a day of the month constraint to the last day when it doesn't exist in the month", function(){
					// April only has 30 days, so day 31 should clamp to April 30
					var t = prepareMock( scheduler.task( "test" ) );
					t.setDayOfTheMonth( 31 );

					var april29 = t
						.getJavaNow()
						.withMonth( javacast( "int", 4 ) )
						.withDayOfMonth( javacast( "int", 29 ) );
					var april30 = t
						.getJavaNow()
						.withMonth( javacast( "int", 4 ) )
						.withDayOfMonth( javacast( "int", 30 ) );

					t.$( "getJavaNow", april29 );
					expect( t.isConstrained() ).toBeTrue( "April 29 should still be constrained when day=31" );

					t.$( "getJavaNow", april30 );
					expect( t.isConstrained() ).toBeFalse( "April 30 (clamped last day) should run when day=31" );
				} );

				xit( "can have a last business day of the month constraint", function(){
					var dateTimeHelper = prepareMock( new coldbox.system.async.time.DateTimeHelper() );
					var mockNow        = dateTimeHelper.now();
					var t              = prepareMock( scheduler.task( "test" ) ).setLastBusinessDay( true );

					// If we are at the last day, increase it
					if ( mockNow.getDayOfMonth() == dateTimeHelper.getLastBusinessDayOfTheMonth().getDayOfMonth() ) {
						mockNow = mockNow.plusDays( javacast( "long", -1 ) );
					}

					t.$( "getJavaNow", mockNow );
					expect( t.isConstrained() ).toBeTrue();

					var lastDayOfTheMonth = DateTimeHelper.getLastBusinessDayOfTheMonth();
					t.$( "getJavaNow", lastDayOfTheMonth );
					expect( t.isConstrained() ).toBeFalse();
				} );

				it( "can have a day of the week constraint", function(){
					var t       = scheduler.task( "test" );
					var mockNow = t.getJavaNow();
					// Reduce date enough to do computations on it
					if ( mockNow.getDayOfWeek().getValue() > 6 ) {
						mockNow = mockNow.minusDays( javacast( "long", 3 ) );
					}

					t.setDayOfTheWeek( mockNow.getDayOfWeek().getValue() + 1 );
					expect( t.isConstrained() ).toBeTrue( "Constrained!!" );

					t.setDayOfTheWeek(
						t.getJavaNow()
							.getDayOfWeek()
							.getValue()
					);
					expect( t.isConstrained() ).toBeFalse( "Should execute" );
				} );

				it( "can have a weekend constraint", function(){
					var t = scheduler.task( "test" ).setWeekends( true );

					// build a weekend date
					var mockNow   = t.getJavaNow();
					var dayOfWeek = mockNow.getDayOfWeek().getValue();

					if ( dayOfWeek < 6 ) {
						mockNow = mockNow.plusDays( javacast( "long", 6 - dayOfWeek ) );
					}

					prepareMock( t ).$( "getJavaNow", mockNow );
					expect( t.isConstrained() ).toBeFalse(
						"Weekend day (#mockNow.getDayOfWeek().getvalue()#) should pass"
					);

					// Test non weekend
					mockNow = mockNow.minusDays( javacast( "long", 3 ) );
					t.$( "getJavaNow", mockNow );
					expect( t.isConstrained() ).toBeTrue(
						"Weekday (#mockNow.getDayOfWeek().getvalue()#) should be constrained"
					);
				} );

				it( "can have a weekday constraint", function(){
					var t = scheduler.task( "test" ).setWeekdays( true );

					// build a weekday date
					var mockNow   = t.getJavaNow();
					var dayOfWeek = mockNow.getDayOfWeek().getValue();
					if ( dayOfWeek >= 6 ) {
						mockNow = mockNow.minusDays( javacast( "long", 3 ) );
					}

					prepareMock( t ).$( "getJavaNow", mockNow );
					expect( t.isConstrained() ).toBeFalse(
						"Weekday (#mockNow.getDayOfWeek().getvalue()#) should pass"
					);

					// Test weekend
					mockNow = mockNow.plusDays( javacast( "long", 6 - mockNow.getDayOfWeek().getValue() ) );
					t.$( "getJavaNow", mockNow );
					expect( t.isConstrained() ).toBeTrue(
						"Weekend (#mockNow.getDayOfWeek().getvalue()#) should be constrained"
					);
				} );

				story( "can restrict tasks via a start on constraint", function(){
					given( "a valid start on constraint", function(){
						then( "it should run the task", function(){
							var targetDate = "01/01/2022";
							var t          = scheduler
								.task( "test" )
								.everyDay()
								.startOn( "01/01/2022", "09:00" );
							expect( t.isConstrained() ).toBeFalse(
								"Task should run as #now()# is after #targetDate#"
							);
						} );
					} );
					given( "an invalid start on constraint", function(){
						then( "it should not allow the task to run yet", function(){
							var targetDate = dateFormat( dateAdd( "d", 5, now() ), "yyyy-MM-dd" );
							var t          = scheduler
								.task( "test" )
								.everyDay()
								.startOn( targetDate );
							expect( t.isConstrained() ).toBeTrue(
								"Task should NOT run as #now()# is NOT after #targetDate#"
							);
						} );
					} );
				} );

				story( "can restrict tasks via a end on constraint", function(){
					given( "a valid end on constraint", function(){
						then( "it should run the task", function(){
							var targetDate = dateFormat( dateAdd( "d", 5, now() ), "yyyy-MM-dd" );
							var t          = scheduler
								.task( "test" )
								.everyDay()
								.endOn( targetDate, "09:00" );
							expect( t.isConstrained() ).toBeFalse(
								"Task should run as #now()# is before #targetDate#"
							);
						} );
					} );
					given( "an invalid end on constraint", function(){
						then( "it should not allow the task to run yet", function(){
							var targetDate = dateFormat( dateAdd( "d", -5, now() ), "yyyy-MM-dd" );
							var t          = scheduler
								.task( "test" )
								.everyDay()
								.endOn( targetDate );
							expect( t.isConstrained() ).toBeTrue(
								"Task should NOT run as #now()# is NOT before #targetDate#"
							);
						} );
					} );
				} );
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
