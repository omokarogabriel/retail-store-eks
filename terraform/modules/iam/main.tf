

resource "aws_iam_policy" "eks_cluster_policy" {
  name   = "${var.cluster_name}-cluster-policy"
  policy = file("${path.module}/eks-cluster-policy.json")
}

resource "aws_iam_role_policy_attachment" "eks_cluster_custom" {
  role       = aws_iam_role.eks_cluster_role.name
  policy_arn = aws_iam_policy.eks_cluster_policy.arn
}



resource "aws_iam_policy" "eks_node_policy" {
  name   = "${var.cluster_name}-node-policy"
  policy = file("${path.module}/eks-node-policy.json")
}

resource "aws_iam_role_policy_attachment" "eks_node_custom" {
  role       = aws_iam_role.eks_node_role.name
  policy_arn = aws_iam_policy.eks_node_policy.arn
}
