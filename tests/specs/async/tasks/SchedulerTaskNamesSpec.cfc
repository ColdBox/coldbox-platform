/**
 * Scheduler task names specs (COLDBOX-1489)
 */
component extends="tests.specs.async.BaseAsyncSpec" {

	/*********************************** BDD SUITES ***********************************/

	function beforeAll(){
		variables.asyncManager = new coldbox.system.async.AsyncManager();
	}

	function run( testResults, testBox ){
		describe( "Scheduler task names", function(){
			beforeEach( function( currentSpec ){
				variables.scheduler = asyncManager.newScheduler( "bdd-test" );
			} );

			afterEach( function( currentSpec ){
				variables.scheduler.shutdown( true );
			} );

			it( "rejects a blank task name (COLDBOX-1489)", function(){
				expect( function(){
					scheduler.task( "" );
				} ).toThrow( "InvalidTaskNameException" );
				expect( function(){
					scheduler.task( "   " );
				} ).toThrow( "InvalidTaskNameException" );
				expect( scheduler.getRegisteredTasks() ).toBeEmpty();
			} );

			it( "replaces a task registered under an existing name (COLDBOX-1489)", function(){
				scheduler.task( "dup" ).setMetaKey( "id", "first" );
				scheduler.task( "dup" ).setMetaKey( "id", "second" );
				var record = scheduler.getTaskRecord( "dup" );
				expect( scheduler.getRegisteredTasks() ).toHaveLength( 1 );
				expect( record.task.getMeta().id ).toBe( "second" );
			} );

			it( "cancels the replaced task when it was already scheduled (COLDBOX-1489)", function(){
				try {
					var first = scheduler.task( "dup" );
					first.call( function(){
						return 1;
					} );
					first.every( 1, "hours" ).delay( 1, "hours" );
					scheduler.startupTask( "dup" );
					var future = scheduler.getTaskRecord( "dup" ).future;
					expect( future.isCancelled() ).toBeFalse();

					scheduler.task( "dup" );
					expect( future.isCancelled() ).toBeTrue();
				} finally {
					scheduler.shutdown( true );
				}
			} );
		} );
	}

}
