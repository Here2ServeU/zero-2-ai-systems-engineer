# Unit tests with a mock AWS: free, no account needed.
#   cd stage-3-ship/aws && terraform init -backend=false && terraform test
#
# These protect the most important security promises of the chapter: only
# YOUR repository, in the RIGHT situation, can use each role.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
    }
  }
  mock_resource "aws_ecr_repository" {
    defaults = {
      arn            = "arn:aws:ecr:us-east-1:123456789012:repository/zero2ai/fraud-api"
      repository_url = "123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/test"
    }
  }
}

variables {
  github_repository = "student/zero-2-ai-systems-engineer"
  state_bucket      = "zero2ai-tfstate-123456789012-us-east-1"
}

run "release_role_only_trusts_the_release_environment" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = strcontains(aws_iam_role.release.assume_role_policy, "repo:student/zero-2-ai-systems-engineer:environment:aws-release")
    error_message = "The release role must only trust the aws-release environment of this repo."
  }

  assert {
    condition     = !strcontains(aws_iam_role.release.assume_role_policy, "pull_request")
    error_message = "Pull requests (which can come from forks) must never get push rights."
  }
}

run "apply_role_needs_the_protected_environment" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = strcontains(aws_iam_role.apply.assume_role_policy, ":environment:aws-dev")
    error_message = "Apply must only be possible through the aws-dev environment."
  }
}

run "registry_tags_are_immutable_and_scanned" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = aws_ecr_repository.app.image_tag_mutability == "IMMUTABLE"
    error_message = "Image tags must be immutable."
  }

  assert {
    condition     = aws_ecr_repository.app.image_scanning_configuration[0].scan_on_push == true
    error_message = "Every push must be scanned."
  }
}

run "release_can_push_only_one_repository" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = strcontains(aws_iam_role_policy.release.policy, "repository/zero2ai/fraud-api")
    error_message = "Push rights must be scoped to the fraud-api repository."
  }

  assert {
    condition     = !strcontains(aws_iam_role_policy.release.policy, "ecr:DeleteRepository")
    error_message = "The release robot must not be able to delete repositories."
  }
}

run "apply_iam_is_fenced_to_chapter_08" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = strcontains(aws_iam_role_policy.apply_iam.policy, "role/zero2ai-ch08-*")
    error_message = "Apply may only manage IAM roles named zero2ai-ch08-*."
  }
}

run "rejects_a_url_instead_of_owner_name" {
  command = plan

  variables {
    github_repository = "https://github.com/student/repo"
  }

  expect_failures = [var.github_repository]
}
