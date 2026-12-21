"
The base of the tests that write a flow and its instance into a Soil database and read them back. It owns one database per test class, created in #setUp and deleted in #tearDown, whether the test passed or not. The database lies at a path relative to the working directory of the image, like the ones of Soil's own tests, and is named after the test class so that two test classes never share one.

A test stores with #store:at: and goes on with #commitAndReload: the transaction is committed and a new one begun, and everything the test fetches from #fetch: afterwards comes out of the database, not out of a variable that still holds what was stored. That is the point of these tests; a scenario that keeps its objects in temporaries proves nothing about loading.

Uses nothing of ApptiveGrid: the only database is Soil-Core, so that the run needs Pharo, FluxBase and Soil and no more.
"
Class {
	#name : 'FBSoilTestCase',
	#superclass : 'FBTest',
	#instVars : [
		'soil',
		'transaction'
	],
	#category : 'FluxBase-Soil-Tests',
	#package : 'FluxBase-Soil-Tests'
}

{ #category : 'testing' }
FBSoilTestCase class >> isAbstract [

	^ self == FBSoilTestCase
]

{ #category : 'asserting' }
FBSoilTestCase >> assertTheGraphIsSharedBy: anInstance [
	"the scenarios are about a graph whose nodes, transitions and flow are clusters of their own. After loading, what refers to them holds proxies; a copy of the graph inside the instance would hold the objects themselves, and the scenario would test something else"

	self assert: anInstance flow isSoilProxy.
	anInstance flow nodes do: [ :each |
		self assert: each isSoilProxy.
		each outgoing do: [ :transition | self assert: transition isSoilProxy ] ]
]

{ #category : 'running' }
FBSoilTestCase >> commitAndReload [
	"end the transaction, so that what was stored is in the database, and begin a new one in which nothing is loaded yet"

	transaction commit.
	transaction := soil newTransaction
]

{ #category : 'private' }
FBSoilTestCase >> databasePath [

	^ ('fluxbase-soil-tests-' , self class name) asFileReference
]

{ #category : 'private' }
FBSoilTestCase >> fetch: aKey [
	"the object stored under aKey, read from the database in the current transaction"

	^ transaction root at: aKey
]

{ #category : 'private' }
FBSoilTestCase >> nodeNamed: aString in: aFlow [

	^ aFlow nodes detect: [ :each | each name = aString ]
]

{ #category : 'private' }
FBSoilTestCase >> recordCount [
	"how many records the database holds: the objects written into its first segment so far, the root of the database among them"

	^ (soil objectRepository segmentAt: 1) lastObjectIndex
]

{ #category : 'running' }
FBSoilTestCase >> setUp [

	super setUp.
	soil := Soil path: self databasePath.
	soil
		destroy;
		initializeFilesystem.
	transaction := soil newTransaction.
	transaction root: SoilPersistentDictionary new
]

{ #category : 'private' }
FBSoilTestCase >> store: anObject at: aKey [
	"put anObject under aKey into the root of the database; it reaches the database with the next #commitAndReload"

	transaction root at: aKey put: anObject
]

{ #category : 'running' }
FBSoilTestCase >> tearDown [

	[ soil ifNotNil: [ soil destroy ] ] ensure: [ super tearDown ]
]
