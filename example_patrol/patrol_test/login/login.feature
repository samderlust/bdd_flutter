Feature: Login

  Background:
    Given the app is running

  Scenario Outline: Log in
    When I log in as "<user>"
    Then I see "Welcome, <user>!"

    Examples:
      | user |
      | ann  |
      | bob  |

  Scenario: The app survives going to the background
    When I leave the app and come back
    Then I see "Login"
