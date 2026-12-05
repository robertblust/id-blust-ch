# What this root makes, planned and applied against mocked providers, for both grant models: the
# roles, the grants, the applications and the sign_in block each site's chat.json copies; sign-in
# with Google, with Microsoft and with GitHub, each absent while it has no client and, with one, a
# way in that opens an account only while open_sign_up is on; and the link check, which ZITADEL
# calls whenever any of them is there and which alone links by address. The keys are passed as
# admin_key and the three client secrets, since a mock provider cannot stand in for the ephemeral
# secret reads,
# and the Google provider is the real one with a token that is never sent: with them set, this
# root asks Google for nothing.
provider "google" {
  project      = "test"
  access_token = "unused"
}

mock_provider "zitadel" {
  mock_data "zitadel_orgs" {
    defaults = { ids = ["100"] }
  }
  mock_resource "zitadel_project" {
    defaults = { id = "200" }
  }
  mock_resource "zitadel_org" {
    defaults = { id = "300" }
  }
  mock_resource "zitadel_application_oidc" {
    defaults = { client_id = "client" }
  }
  mock_resource "zitadel_idp_google" {
    defaults = { id = "400" }
  }
  mock_resource "zitadel_idp_azure_ad" {
    defaults = { id = "500" }
  }
  mock_resource "zitadel_idp_github" {
    defaults = { id = "700" }
  }
  mock_resource "zitadel_machine_user" {
    defaults = { id = "600" }
  }
  mock_resource "zitadel_org_member" {
    defaults = { id = "610" }
  }
  mock_resource "zitadel_action_target" {
    defaults = { id = "620" }
  }
  mock_resource "zitadel_action_execution_response" {
    defaults = { id = "630" }
  }
}

variables {
  admin_key = "{}"
  # The client ids the root names by default are the live ones; a run that is not about Google,
  # Microsoft or GitHub names none, so no run reads a real secret, and the runs about them name
  # their own.
  google_client_id    = null
  microsoft_client_id = null
  github_client_id    = null
  # CI sets TF_VAR_smtp_user for the root, and a test reads the environment too, so a run that
  # is not about mail names no account and none reads the real app password; the mail run names
  # its own.
  smtp_user = null
}

run "cross_organization" {
  command = apply

  variables {
    open_sign_up = false
  }

  assert {
    condition     = zitadel_default_lockout_policy.this.max_password_attempts == 10 && zitadel_default_lockout_policy.this.max_otp_attempts == 10
    error_message = "Ten wrong passwords or ten wrong codes lock an account."
  }
  assert {
    condition     = length(zitadel_email_provider_smtp.gmail) == 0
    error_message = "Without the mail's account ZITADEL has no mail provider."
  }
  assert {
    condition     = join(",", sort([zitadel_default_invite_user_message_text.en.language, zitadel_default_invite_user_message_text.de.language, zitadel_default_verify_email_message_text.en.language, zitadel_default_verify_email_message_text.de.language])) == "de,de,en,en" && zitadel_default_hosted_login_translation.en.language == "en" && zitadel_default_hosted_login_translation.de.language == "de"
    error_message = "The invitation, the verification mail and the login's texts are written in English and German."
  }
  assert {
    condition = alltrue([for t in [
      zitadel_default_invite_user_message_text.de.text, zitadel_default_invite_user_message_text.de.subject,
      zitadel_default_verify_email_message_text.de.text, zitadel_default_verify_email_message_text.de.subject,
      zitadel_default_hosted_login_translation.de.translations,
    ] : !strcontains(t, "ß")])
    error_message = "Swiss Standard German writes ss, never ß."
  }
  assert {
    condition = alltrue([for t in [
      zitadel_default_invite_user_message_text.de.text, zitadel_default_invite_user_message_text.de.subject,
      zitadel_default_verify_email_message_text.de.text, zitadel_default_verify_email_message_text.de.subject,
      zitadel_default_hosted_login_translation.de.translations,
    ] : !can(regex("\\b(Sie|Ihr|Ihre|Ihren|Ihrem|Ihrer|Ihres|Ihnen)\\b", t))])
    error_message = "id.blust.ch's German says du, never Sie."
  }
  assert {
    condition     = strcontains(zitadel_default_verify_email_message_text.en.text, "{{.Code}}") && strcontains(zitadel_default_verify_email_message_text.de.text, "{{.Code}}")
    error_message = "The verification mail carries its code, for a reader whose mail client hides the button."
  }

  assert {
    condition     = join(",", sort(keys(zitadel_project_role.role))) == "fable,haiku,opus,sonnet-5-5"
    error_message = "The project holds the four model roles."
  }
  assert {
    condition     = length(zitadel_project_grant.site) == 2 && alltrue([for g in zitadel_project_grant.site : length(g.role_keys) == 4])
    error_message = "The project is granted to the two other organizations with every role."
  }
  assert {
    condition     = output.sign_in["https://blust.ch"] == { issuer = "https://id.blust.ch", project_id = "200", org_id = "100", client_id = "client" }
    error_message = "blust.ch's sign_in names the issuer, the project, its own organization and its client."
  }
  assert {
    condition     = output.sign_in["https://guestgraph.io"].org_id == "300" && !contains(keys(output.sign_in["https://guestgraph.io"]), "role_prefix")
    error_message = "Another site's sign_in names its own organization and no role prefix."
  }
  assert {
    condition     = join(",", zitadel_application_oidc.site["companygraph.io"].redirect_uris) == "https://companygraph.io/" && zitadel_application_oidc.site["companygraph.io"].auth_method_type == "OIDC_AUTH_METHOD_TYPE_NONE"
    error_message = "Each site's application is a public client returning to the site's origin."
  }
  assert {
    condition     = zitadel_default_login_policy.this.allow_register == false && zitadel_default_login_policy.this.hide_password_reset == true
    error_message = "Nobody registers, and no reset link promises a mail that never comes."
  }
  assert {
    condition     = length(zitadel_idp_google.google) == 0 && zitadel_default_login_policy.this.allow_external_idp == false && length(coalesce(zitadel_default_login_policy.this.idps, [])) == 0
    error_message = "Without a Google client there is no Google provider, and no external sign-in."
  }
  assert {
    condition     = length(zitadel_idp_azure_ad.microsoft) == 0
    error_message = "Without a Microsoft client there is no Microsoft provider."
  }
  assert {
    condition     = !strcontains(zitadel_default_invite_user_message_text.en.text, "Microsoft") && !strcontains(zitadel_default_invite_user_message_text.de.text, "Microsoft")
    error_message = "The invitation names Microsoft only while the login shows it."
  }
  assert {
    condition     = length(zitadel_idp_github.github) == 0 && !strcontains(zitadel_default_invite_user_message_text.en.text, "GitHub") && !strcontains(zitadel_default_invite_user_message_text.de.text, "GitHub")
    error_message = "Without a GitHub client there is no GitHub provider, and the invitation does not name it."
  }
  assert {
    condition     = strcontains(zitadel_default_invite_user_message_text.en.text, "with your Google account or a passkey") && strcontains(zitadel_default_invite_user_message_text.de.text, "mit deinem Google-Konto oder einem Passkey")
    error_message = "With Google alone, the invitation's words are as they were."
  }
}

run "google" {
  command = apply

  variables {
    open_sign_up         = false
    google_client_id     = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret = "unused"
  }

  assert {
    condition     = zitadel_idp_google.google[0].is_creation_allowed == false && zitadel_idp_google.google[0].is_auto_creation == false
    error_message = "With open_sign_up off, Google opens no account: it allows no creation and creates nobody on its own."
  }
  assert {
    condition     = zitadel_idp_google.google[0].is_linking_allowed == true && zitadel_idp_google.google[0].is_auto_update == false
    error_message = "A Google account may be linked to a user, and Google leaves the user's data as the owner made it."
  }
  assert {
    condition     = join(",", sort(tolist(zitadel_idp_google.google[0].scopes))) == "email,openid,profile"
    error_message = "Google is asked for openid, profile and email only."
  }
  assert {
    condition     = zitadel_idp_google.google[0].client_secret == null
    error_message = "The client secret is write-only and not in the state."
  }
  assert {
    condition     = zitadel_default_login_policy.this.allow_external_idp == true && join(",", tolist(zitadel_default_login_policy.this.idps)) == "400"
    error_message = "The login offers external sign-in, and Google alone."
  }
  assert {
    condition     = zitadel_default_login_policy.this.allow_register == false
    error_message = "Registration stays off with Google on."
  }
  assert {
    condition     = length(coalesce(zitadel_default_login_policy.this.second_factors, [])) == 0 && zitadel_default_login_policy.this.force_mfa == false && zitadel_default_login_policy.this.force_mfa_local_only == false
    error_message = "No second factor can be added or is forced, so none stands in front of a Google sign-in."
  }
  assert {
    condition     = zitadel_default_login_policy.this.passwordless_type == "PASSWORDLESS_TYPE_ALLOWED"
    error_message = "Passkeys stay allowed."
  }
}

run "microsoft" {
  command = apply

  variables {
    open_sign_up            = false
    microsoft_client_id     = "0123abcd-4567-89ef-0123-456789abcdef"
    microsoft_client_secret = "unused"
  }

  assert {
    condition     = zitadel_idp_azure_ad.microsoft[0].is_creation_allowed == false && zitadel_idp_azure_ad.microsoft[0].is_auto_creation == false
    error_message = "With open_sign_up off, Microsoft opens no account: it allows no creation and creates nobody on its own."
  }
  assert {
    condition     = zitadel_idp_azure_ad.microsoft[0].email_verified == false && zitadel_idp_azure_ad.microsoft[0].auto_linking == "AUTO_LINKING_OPTION_UNSPECIFIED"
    error_message = "Microsoft links to no user by itself: any organization's directory may set a user's address, so it is never taken as verified, and nothing auto-links."
  }
  assert {
    condition     = zitadel_idp_azure_ad.microsoft[0].is_linking_allowed == true && zitadel_idp_azure_ad.microsoft[0].is_auto_update == false
    error_message = "A person may link Microsoft to their user, and Microsoft leaves the user's data as the owner made it."
  }
  assert {
    condition     = zitadel_idp_azure_ad.microsoft[0].tenant_type == "AZURE_AD_TENANT_TYPE_COMMON" && zitadel_idp_azure_ad.microsoft[0].tenant_id == null
    error_message = "Microsoft takes work, school and personal accounts alike."
  }
  assert {
    condition     = join(",", sort(tolist(zitadel_idp_azure_ad.microsoft[0].scopes))) == "User.Read,email,openid,profile"
    error_message = "Microsoft is asked for openid, profile, email and User.Read only."
  }
  assert {
    condition     = zitadel_idp_azure_ad.microsoft[0].client_secret == null
    error_message = "The client secret is write-only and not in the state."
  }
  assert {
    condition     = zitadel_default_login_policy.this.allow_external_idp == true && join(",", tolist(zitadel_default_login_policy.this.idps)) == "500"
    error_message = "With Microsoft alone named, the login offers external sign-in with Microsoft alone."
  }
  assert {
    condition     = zitadel_default_login_policy.this.allow_register == false
    error_message = "Registration stays off with Microsoft on."
  }
  assert {
    condition     = strcontains(zitadel_default_invite_user_message_text.en.text, "Google or Microsoft account") && strcontains(zitadel_default_invite_user_message_text.de.text, "Google- oder Microsoft-Konto")
    error_message = "With Microsoft on, the invitation names it."
  }
}

run "google_and_microsoft" {
  command = apply

  variables {
    google_client_id        = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret    = "unused"
    microsoft_client_id     = "0123abcd-4567-89ef-0123-456789abcdef"
    microsoft_client_secret = "unused"
  }

  assert {
    condition     = zitadel_default_login_policy.this.allow_external_idp == true && join(",", sort(tolist(zitadel_default_login_policy.this.idps))) == "400,500"
    error_message = "The login offers external sign-in with Google and Microsoft, and nothing else."
  }
  assert {
    condition     = zitadel_action_target.link_check[0].endpoint == "https://id.blust.ch/link-check/call?google=400&microsoft=500&github="
    error_message = "The link check is told both providers' ids, and an empty one for a GitHub that is not there."
  }
}

run "github" {
  command = apply

  variables {
    open_sign_up         = false
    github_client_id     = "Ov23liAbCdEfGhIjKlMn"
    github_client_secret = "unused"
  }

  assert {
    condition     = zitadel_idp_github.github[0].is_creation_allowed == false && zitadel_idp_github.github[0].is_auto_creation == false
    error_message = "With open_sign_up off, GitHub opens no account: it allows no creation and creates nobody on its own."
  }
  assert {
    condition     = zitadel_idp_github.github[0].auto_linking == "AUTO_LINKING_OPTION_UNSPECIFIED"
    error_message = "GitHub links to no user by itself: ZITADEL calls every GitHub address verified, so only the link check links by address."
  }
  assert {
    condition     = zitadel_idp_github.github[0].is_linking_allowed == true && zitadel_idp_github.github[0].is_auto_update == false
    error_message = "A person may link GitHub to their user, and GitHub leaves the user's data as the owner made it."
  }
  assert {
    condition     = join(",", tolist(zitadel_idp_github.github[0].scopes)) == "user:email" && zitadel_idp_github.github[0].name == "GitHub"
    error_message = "GitHub is asked for user:email only."
  }
  assert {
    condition     = zitadel_idp_github.github[0].client_secret == null
    error_message = "The client secret is write-only and not in the state."
  }
  assert {
    condition     = zitadel_default_login_policy.this.allow_external_idp == true && join(",", tolist(zitadel_default_login_policy.this.idps)) == "700"
    error_message = "With GitHub alone named, the login offers external sign-in with GitHub alone."
  }
  assert {
    condition     = zitadel_action_target.link_check[0].endpoint == "https://id.blust.ch/link-check/call?google=&microsoft=&github=700" && length(zitadel_action_execution_response.link_check) == 1
    error_message = "With GitHub alone named, the link check runs and is told GitHub's id."
  }
  assert {
    condition     = strcontains(zitadel_default_invite_user_message_text.en.text, "with your Google or GitHub account or a passkey") && strcontains(zitadel_default_invite_user_message_text.de.text, "mit deinem Google- oder GitHub-Konto oder einem Passkey")
    error_message = "With GitHub on and Microsoft off, the invitation names Google and GitHub."
  }
}

run "github_sign_up_on" {
  command = apply

  variables {
    github_client_id     = "Ov23liAbCdEfGhIjKlMn"
    github_client_secret = "unused"
  }

  assert {
    condition     = zitadel_idp_github.github[0].is_creation_allowed == true && zitadel_idp_github.github[0].is_auto_creation == false
    error_message = "With open_sign_up on, GitHub opens an account, and only after the person has seen the registration form."
  }
}

run "all_three" {
  command = apply

  variables {
    google_client_id        = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret    = "unused"
    microsoft_client_id     = "0123abcd-4567-89ef-0123-456789abcdef"
    microsoft_client_secret = "unused"
    github_client_id        = "0123456789abcdef0123"
    github_client_secret    = "unused"
  }

  assert {
    condition     = join(",", sort(tolist(zitadel_default_login_policy.this.idps))) == "400,500,700"
    error_message = "The login offers external sign-in with Google, Microsoft and GitHub, and nothing else."
  }
  assert {
    condition     = zitadel_action_target.link_check[0].endpoint == "https://id.blust.ch/link-check/call?google=400&microsoft=500&github=700"
    error_message = "The link check is told all three providers' ids."
  }
  assert {
    condition     = strcontains(zitadel_default_invite_user_message_text.en.text, "with your Google, Microsoft or GitHub account or a passkey") && strcontains(zitadel_default_invite_user_message_text.de.text, "mit deinem Google-, Microsoft- oder GitHub-Konto oder einem Passkey")
    error_message = "With all three on, the invitation names all three, with no serial comma in English and the open hyphens in German."
  }
}

run "github_client_id_shape" {
  command = plan

  variables {
    github_client_id = "Iv23liAbCdEfGhIjKlMn"
  }

  expect_failures = [var.github_client_id]
}

run "sign_up_off" {
  command = apply

  variables {
    open_sign_up            = false
    google_client_id        = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret    = "unused"
    microsoft_client_id     = "0123abcd-4567-89ef-0123-456789abcdef"
    microsoft_client_secret = "unused"
    github_client_id        = "Ov23liAbCdEfGhIjKlMn"
    github_client_secret    = "unused"
  }

  assert {
    condition     = zitadel_default_login_policy.this.allow_register == false && zitadel_idp_google.google[0].is_creation_allowed == false && zitadel_idp_azure_ad.microsoft[0].is_creation_allowed == false && zitadel_idp_github.github[0].is_creation_allowed == false
    error_message = "With open_sign_up off, nobody registers and no provider opens an account."
  }
  assert {
    condition     = zitadel_default_login_policy.this.force_mfa == false && zitadel_default_login_policy.this.force_mfa_local_only == false && length(coalesce(zitadel_default_login_policy.this.second_factors, [])) == 0 && zitadel_default_login_policy.this.mfa_init_skip_lifetime == "720h0m0s"
    error_message = "With open_sign_up off, no second factor can be added or is forced."
  }
  assert {
    condition     = zitadel_default_login_policy.this.hide_password_reset == true
    error_message = "With open_sign_up off, nobody holds a password, so the reset link stays hidden."
  }
  assert {
    condition     = length(zitadel_action_target.link_check) == 1 && length(zitadel_action_execution_response.link_check) == 1
    error_message = "The link check runs with open_sign_up off too."
  }
  assert {
    condition     = zitadel_instance_restrictions.this.disallow_public_org_registration == true
    error_message = "With open_sign_up off, nobody opens an organization at the login."
  }
}

# open_sign_up is left at its default here, so this run also holds that the default is on.
run "sign_up_on" {
  command = apply

  variables {
    google_client_id        = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret    = "unused"
    microsoft_client_id     = "0123abcd-4567-89ef-0123-456789abcdef"
    microsoft_client_secret = "unused"
    github_client_id        = "Ov23liAbCdEfGhIjKlMn"
    github_client_secret    = "unused"
  }

  assert {
    condition     = zitadel_default_login_policy.this.allow_register == true
    error_message = "With open_sign_up on, anyone may register."
  }
  assert {
    condition     = zitadel_idp_google.google[0].is_creation_allowed == true && zitadel_idp_azure_ad.microsoft[0].is_creation_allowed == true && zitadel_idp_github.github[0].is_creation_allowed == true && zitadel_idp_google.google[0].is_auto_creation == false && zitadel_idp_azure_ad.microsoft[0].is_auto_creation == false && zitadel_idp_github.github[0].is_auto_creation == false
    error_message = "With open_sign_up on, Google, Microsoft and GitHub open an account, and only after the person has seen the registration form."
  }
  assert {
    condition     = zitadel_default_login_policy.this.force_mfa == true && zitadel_default_login_policy.this.force_mfa_local_only == true
    error_message = "With open_sign_up on, a password sign-in needs a second factor, and Google, Microsoft, GitHub and a passkey do not."
  }
  assert {
    condition     = join(",", sort(tolist(zitadel_default_login_policy.this.second_factors))) == "SECOND_FACTOR_TYPE_OTP,SECOND_FACTOR_TYPE_U2F" && zitadel_default_login_policy.this.mfa_init_skip_lifetime == "0s"
    error_message = "With open_sign_up on, the second factor is an authenticator app or a security key, and its setup cannot be put off."
  }
  assert {
    condition     = zitadel_default_login_policy.this.hide_password_reset == false
    error_message = "With open_sign_up on, a person who chose a password can reset it."
  }
  assert {
    condition     = zitadel_default_login_policy.this.passwordless_type == "PASSWORDLESS_TYPE_ALLOWED" && zitadel_idp_google.google[0].auto_linking == "AUTO_LINKING_OPTION_UNSPECIFIED" && zitadel_idp_azure_ad.microsoft[0].auto_linking == "AUTO_LINKING_OPTION_UNSPECIFIED" && zitadel_idp_azure_ad.microsoft[0].email_verified == false && zitadel_idp_github.github[0].auto_linking == "AUTO_LINKING_OPTION_UNSPECIFIED"
    error_message = "With open_sign_up on, passkeys stay allowed and still only the link check links by address."
  }
  assert {
    condition     = length(zitadel_action_target.link_check) == 1 && length(zitadel_action_execution_response.link_check) == 1
    error_message = "The link check runs with open_sign_up on."
  }
  assert {
    condition     = zitadel_instance_restrictions.this.disallow_public_org_registration == true
    error_message = "With open_sign_up on, anyone may open an account and still nobody opens an organization at the login."
  }
}

run "link_check_with_google" {
  command = apply

  variables {
    google_client_id     = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret = "unused"
  }

  assert {
    condition     = zitadel_action_target.link_check[0].target_type == "REST_CALL" && zitadel_action_target.link_check[0].payload_type == "PAYLOAD_TYPE_JWT"
    error_message = "ZITADEL calls the link check and takes its answer, signing each call as a JWT with the instance's own keys."
  }
  assert {
    condition     = zitadel_action_target.link_check[0].timeout == "10s" && zitadel_action_target.link_check[0].interrupt_on_error == false
    error_message = "A link check that is down or slow leaves the sign-in to go on with its answer unchanged."
  }
  assert {
    condition     = zitadel_action_target.link_check[0].endpoint == "https://id.blust.ch/link-check/call?google=400&microsoft=&github="
    error_message = "The link check is told Google's id, and an empty one for a Microsoft and a GitHub that are not there."
  }
  assert {
    condition     = zitadel_action_execution_response.link_check[0].method == "/zitadel.user.v2.UserService/RetrieveIdentityProviderIntent" && join(",", zitadel_action_execution_response.link_check[0].target_ids) == "620"
    error_message = "The link check is called on every answer of RetrieveIdentityProviderIntent, and nowhere else."
  }
  assert {
    condition     = zitadel_machine_user.link_check[0].user_name == "link-check" && zitadel_machine_user.link_check[0].org_id == "100" && !coalesce(zitadel_machine_user.link_check[0].with_secret, false)
    error_message = "The link check's machine user is link-check in blust.ch, with no secret in the state."
  }
  assert {
    condition     = zitadel_org_member.link_check[0].org_id == "100" && zitadel_org_member.link_check[0].user_id == "600" && join(",", tolist(zitadel_org_member.link_check[0].roles)) == "ORG_USER_MANAGER"
    error_message = "link-check is a user manager of blust.ch, and nothing more."
  }
}

run "no_link_check_without_providers" {
  command = apply

  assert {
    condition     = length(zitadel_machine_user.link_check) == 0 && length(zitadel_org_member.link_check) == 0 && length(zitadel_action_target.link_check) == 0 && length(zitadel_action_execution_response.link_check) == 0
    error_message = "Without Google or Microsoft there is no link check, no machine user and no execution."
  }
}

run "google_does_not_auto_link" {
  command = apply

  variables {
    google_client_id     = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
    google_client_secret = "unused"
  }

  assert {
    condition     = zitadel_idp_google.google[0].auto_linking == "AUTO_LINKING_OPTION_UNSPECIFIED"
    error_message = "ZITADEL links no Google account by address, since login v2 would link into an account whose address was never verified; the link check links instead."
  }
}

run "mail" {
  command = apply

  variables {
    smtp_user     = "mail@example.com"
    smtp_password = "unused"
  }

  assert {
    condition     = zitadel_email_provider_smtp.gmail[0].host == "smtp.gmail.com:587" && zitadel_email_provider_smtp.gmail[0].tls == true && zitadel_email_provider_smtp.gmail[0].set_active == true
    error_message = "ZITADEL's mail goes out through Gmail's SMTP server over TLS, and that provider is the active one."
  }
  assert {
    condition     = zitadel_email_provider_smtp.gmail[0].sender_address == "no-reply@blust.ch" && zitadel_email_provider_smtp.gmail[0].sender_name == "blust.ch"
    error_message = "The mail comes from no-reply@blust.ch."
  }
  assert {
    condition     = zitadel_email_provider_smtp.gmail[0].password == null
    error_message = "The app password is write-only and not in the state."
  }
}

run "not_an_smtp_user" {
  command = plan

  variables {
    smtp_user = "not an address"
  }

  expect_failures = [var.smtp_user]
}

run "not_a_google_client_id" {
  command = plan

  variables {
    google_client_id = "my-client"
  }

  expect_failures = [var.google_client_id]
}

run "not_a_microsoft_client_id" {
  command = plan

  variables {
    microsoft_client_id = "my-client"
  }

  expect_failures = [var.microsoft_client_id]
}

run "role_per_site" {
  command = apply

  variables {
    role_per_site = true
  }

  assert {
    condition     = length(zitadel_project_role.role) == 12 && contains(keys(zitadel_project_role.role), "companygraph-io-opus")
    error_message = "Each site has a role per model."
  }
  assert {
    condition     = length(zitadel_project_grant.site) == 0
    error_message = "No organization is granted the project."
  }
  assert {
    condition     = output.sign_in["https://companygraph.io"].role_prefix == "companygraph-io-" && output.sign_in["https://companygraph.io"].org_id == "100"
    error_message = "A site's sign_in names its role prefix and blust.ch, where every grant is."
  }
}
