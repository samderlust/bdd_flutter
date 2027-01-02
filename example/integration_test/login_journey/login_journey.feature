Feature: Login journey
  End to end: the real app with the real auth repository, no mocks.

  Background:
    Given the app is running

  Scenario: Log in and out
    When I log in as "test@test.com" with password "password"
    Then I see "Welcome, Test User!"
    When I tap "Logout"
    Then I see the login form

  Scenario Outline: Wrong credentials
    When I log in as "<email>" with password "<password>"
    Then I see "Invalid credentials"

    Examples:
      | email         | password |
      | test@test.com | nope     |
      | who@test.com  | password |
