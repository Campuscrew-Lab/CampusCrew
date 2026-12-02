export class PilotError extends Error {
  constructor(message: string, public status = 400) {
    super(message);
  }
}

export class FeeApprovalRequired extends PilotError {
  constructor(message: string, public maxFeeStroops: number) {
    super(message, 428);
  }
}
