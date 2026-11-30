{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    kubectl
    kubectx
    kubernetes-helm
    opentofu
    unstable.awscli2 # stable lags; unstable has `aws configure agent-toolkit`
    azure-cli
    google-cloud-sdk
    doctl
    granted # `assume` — fast multi-account AWS role switching
    aws-sam-cli # local Lambda + API Gateway (sam local invoke / start-api)
    awslogs # tail CloudWatch log groups from the terminal
    ssm-session-manager-plugin # aws ssm start-session (the tunnel)
    localstack # local AWS service emulation (EventBridge/Lambda/API GW)
    steampipe # query live AWS as SQL
  ];
}
