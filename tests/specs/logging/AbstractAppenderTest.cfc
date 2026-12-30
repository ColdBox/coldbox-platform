component extends="coldbox.system.testing.BaseModelTest" {

	function setup(){
		logbox   = new coldbox.system.logging.LogBox();
		appender = createMock( className = "coldbox.system.logging.AbstractAppender" );
		appender.init( "mytest", structNew() ).setLogBox( logbox );
	}

	function testIsInited(){
		assertEquals( appender.isInitialized(), false );
		assertEquals( 0, appender.getLevelMin() );
		assertEquals( 4, appender.getLevelMax() );
	}

	function testcanLog(){
		for ( x = 0; x lte 4; x++ ) assertTrue( appender.canLog( x ) );

		assertFalse( appender.canLog( 5 ) );

		appender.setLevelMax( 0 );
		for ( x = 1; x lte 4; x++ ) assertFalse( appender.canLog( x ) );
	}

	/**
	 * COLDBOX-1494: only the appenders that do not need the application skip loading its context
	 */
	function testLogListenerAppContext(){
		var expected = {
			"coldbox.system.logging.AbstractAppender"              : true,
			"coldbox.system.logging.appenders.ConsoleAppender"     : false,
			"coldbox.system.logging.appenders.FileAppender"        : false,
			"coldbox.system.logging.appenders.RollingFileAppender" : false
		}

		for ( var path in expected ) {
			var scheduler = createStub().$( "schedule" )
			var target    = createMock( path )
			target
				.init( "mytest", { filePath : "/tests/logs" } )
				.setLogBox( createStub().$( "getTaskScheduler", scheduler ) )

			target.startLogListener()

			assertEquals(
				expected[ path ],
				scheduler.$callLog().schedule[ 1 ].loadAppContext,
				path
			)
		}
	}

}
