/**
 * Scheduler no callable specs (COLDBOX-1490)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduler no callable", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown( true );
			} );

			it( "reports a task with no callable instead of scheduling it (COLDBOX-1490)", function(){
				try {
					scheduler.task( "empty" ).every( 1, "hours" );
					var good = scheduler.task( "good" );
					good.call( function(){
						return 1;
					} );
					good.every( 1, "hours" );

					var emptyRecord = scheduler.startupTask( "empty" );
					expect( emptyRecord.error ).toBeTrue();
					expect( emptyRecord.errorMessage ).toInclude( "no callable" );
					expect( emptyRecord.scheduledAt ).toBe( "" );
					expect( emptyRecord.future ).toBe( "" );

					// The other tasks of the scheduler still start
					var goodRecord = scheduler.startupTask( "good" );
					expect( goodRecord.error ).toBeFalse();
					expect( goodRecord.scheduledAt ).notToBe( "" );
				} finally {
					scheduler.shutdown( true );
				}
			} );
		} );
	}

}
