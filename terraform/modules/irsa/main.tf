

resource "aws_iam_openid_connect_provider" "eks" {
  url = aws_eks_cluster.this.identity[0].oidc[0].issuer

  client_id_list = ["sts.amazonaws.com"]
  thumbprint_list = ["9e99a48a9960b14926bb7f3b02e22da0ecd6f9a0"] # OIDC thumbprint
}

# resource "aws_iam_role" "s3_access_role" {
#   name = "eks-s3-access"

#   assume_role_policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [{
#       Effect = "Allow"
#       Principal = {
#         Federated = aws_iam_openid_connect_provider.eks.arn
#       }
#       Action = "sts:AssumeRoleWithWebIdentity"
#       Condition = {
#         StringEquals = {
#           "${replace(aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")}:sub" = "system:serviceaccount:default:s3-reader"
#         }
#       }
#     }]
#   })
# }

# resource "aws_iam_policy" "s3_readonly" {
#   name   = "s3-readonly"
#   policy = jsonencode({
#     Version = "2012-10-17",
#     Statement = [{
#       Effect = "Allow",
#       Action = ["s3:GetObject", "s3:ListBucket"],
#       Resource = "*"
#     }]
#   })
# }

# resource "aws_iam_role_policy_attachment" "s3_role_attach" {
#   role       = aws_iam_role.s3_access_role.name
#   policy_arn = aws_iam_policy.s3_readonly.arn
# }
