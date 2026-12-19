--- Without an expected exit code, Lute passes a snapshot that crashes after printing the right output.
return {
	default = { expectedExitCode = 0 },
}
